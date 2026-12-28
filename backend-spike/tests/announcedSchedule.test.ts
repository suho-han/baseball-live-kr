import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

vi.mock('../src/clients/kboClient.js', () => ({
  fetchKboGameDate: vi.fn(),
  fetchKboGameList: vi.fn(),
  fetchKboLiveTextView: vi.fn(),
  fetchKboScheduleList: vi.fn(),
  fetchKboTeamRankDailyPage: vi.fn()
}))

import { announcedGames, announcedGamesAhead } from '../src/services/announcedSchedule.js'
import { getTodayGames } from '../src/services/gameService.js'
import { cleanupGameServiceTestState, mockGameList, mockScheduleList, resetGameServiceTestState } from './gameServiceTestSupport.js'
import type { NormalizedGame } from '../src/models/normalizedGame.js'

function countBy(keys: string[]): Map<string, number> {
  const counts = new Map<string, number>()
  for (const key of keys) counts.set(key, (counts.get(key) ?? 0) + 1)
  return counts
}

describe('announced 2027 schedule', () => {
  beforeEach(() => resetGameServiceTestState())
  afterEach(() => cleanupGameServiceTestState([]))

  it('has the announced totals: 675 games, 135 a team, 15 for every pair, one game a team a day', () => {
    const teams = countBy(announcedGames.flatMap((game) => [game.awayTeam.id, game.homeTeam.id]))
    const pairs = countBy(announcedGames.map((game) => [game.awayTeam.id, game.homeTeam.id].sort().join('-')))
    const teamDays = announcedGames.flatMap((game) => [game.awayTeam.id, game.homeTeam.id].map((id) => `${game.date}${id}`))

    expect(announcedGames).toHaveLength(675)
    expect([...teams.values()]).toEqual(Array(10).fill(135))
    expect([...pairs.values()]).toEqual(Array(45).fill(15))
    expect(new Set(teamDays).size).toBe(teamDays.length)
    expect(announcedGames[0]).toMatchObject({ gameId: '20270320HHLG0', venue: '잠실', startTime: null })
    expect(announcedGames.at(-1)?.date).toBe('20270829')
  })

  it('adds the March games in the off-season without asking KBO for March', async () => {
    mockGameList.mockResolvedValue({ game: [] })
    mockScheduleList.mockResolvedValue({ rows: [] })

    const { date, games } = await getTodayGames('20261227')

    expect(date).toBe('20261227')
    expect(games).toHaveLength(50)
    expect(games.every((game) => game.date.startsWith('202703') && game.status === 'scheduled' && game.teamRecords === null)).toBe(true)
    expect(games.every((game) => game.analysis?.basis?.join() === 'previousSeason' && game.analysis.keyPoints.length === 1)).toBe(true)
    expect(mockGameList.mock.calls).toEqual([['20261227']])
    expect(mockScheduleList.mock.calls).toEqual([['2026', '12']])
  })

  it('leaves a month to KBO while it still has games, then shows the next month', () => {
    const loaded = (...dates: string[]) => dates.map((date) => ({ date }) as NormalizedGame)

    expect(announcedGamesAhead('20270320', loaded('20270320', '20270321'))).toEqual([])
    expect(announcedGamesAhead('20270331', loaded('20270330', '20270331'))[0].date).toBe('20270401')
    expect(announcedGamesAhead('20270320', [])[0].date).toBe('20270320')
  })

  it('adds nothing before the announcement or after the last announced game', () => {
    expect(announcedGamesAhead('20261217', [])).toEqual([])
    expect(announcedGamesAhead('20270830', [])).toEqual([])
  })
})
