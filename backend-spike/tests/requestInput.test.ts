import { DatabaseSync } from 'node:sqlite'
import { beforeEach, describe, expect, it, vi } from 'vitest'

vi.mock('../src/services/gameService.js', () => ({
  getGameById: vi.fn(),
  getTeamStandings: vi.fn(),
  getTodayGames: vi.fn(async () => ({ date: '', games: [] })),
  getTodayGamesRaw: vi.fn()
}))

import { runMigrations } from '../src/db/migrations.js'
import { countRawSources, saveRawSource } from '../src/repositories/rawSourceRepository.js'
import { buildServer } from '../src/server.js'
import { getTodayGames } from '../src/services/gameService.js'
import { BoundedMap } from '../src/utils/boundedMap.js'
import { TEST_DATE } from './testConfig.js'

describe('request input', () => {
  beforeEach(() => {
    vi.mocked(getTodayGames).mockClear()
  })

  it.each([
    '/v1/games/today?date=99999999',
    '/v1/games/today?date=20260230',
    '/v1/games/today?date=19990101',
    `/v1/games/today?date=${TEST_DATE}&date=${TEST_DATE}`,
    '/v1/players/search?q=a&q=b',
    '/v1/players/search?q=a&season=abc',
    '/v1/players/1/season?season=20x6',
    '/v1/games/%zz'
  ])('rejects %s with 400', async (url) => {
    const server = buildServer()
    const response = await server.inject(url)
    await server.close()

    expect(response.statusCode).toBe(400)
    expect(getTodayGames).not.toHaveBeenCalled()
  })

  it('reports a malformed body as a client error', async () => {
    const server = buildServer()
    server.post('/echo', async (request) => request.body)
    const response = await server.inject({
      method: 'POST',
      url: '/echo',
      headers: { 'content-type': 'application/json' },
      payload: '{bad'
    })
    await server.close()

    expect(response.statusCode).toBe(400)
  })

  it('accepts a supported date and a missing date', async () => {
    const server = buildServer()
    const dated = await server.inject(`/v1/games/today?date=${TEST_DATE}`)
    const today = await server.inject('/v1/games/today')
    await server.close()

    expect([dated.statusCode, today.statusCode]).toEqual([200, 200])
  })
})

describe('storage limits', () => {
  it('drops the oldest entry of a full map', () => {
    const map = new BoundedMap<string, number>(2)
    map.set('a', 1).set('b', 2).set('a', 3).set('c', 4)

    expect([...map]).toEqual([['a', 3], ['c', 4]])
  })

  it('keeps only the newest responses of each request', () => {
    const db = new DatabaseSync(':memory:')
    runMigrations(db)
    process.env.BASEBALL_LIVE_KR_DB_ENABLED = '1'
    const save = (requestKey: string, version: number) => saveRawSource({
      source: 'kbo-official',
      endpoint: 'LiveTextView2',
      requestKey,
      body: `version ${version}`,
      fetchedAt: new Date(version * 1000).toISOString()
    }, db)

    save('other', 0)
    for (let version = 1; version <= 9; version += 1) save('game', version)
    delete process.env.BASEBALL_LIVE_KR_DB_ENABLED

    expect(countRawSources(db)).toBe(6)
    const newest = db.prepare("select body from raw_sources where request_key = 'game' order by fetched_at").all()
    expect(newest.map((row) => row.body)).toEqual([5, 6, 7, 8, 9].map((version) => `version ${version}`))
  })
})
