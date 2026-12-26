import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

vi.mock('../src/clients/kboClient.js', () => ({
  fetchKboGameDate: vi.fn(),
  fetchKboGameList: vi.fn(),
  fetchKboLiveTextView: vi.fn(),
  fetchKboScheduleList: vi.fn(),
  fetchKboTeamRankDailyPage: vi.fn()
}))

import { getTodayGames } from '../src/services/gameService.js'
import { loadKboMonthGameSource } from '../src/services/monthScheduleSource.js'
import {
  buildMonthGameList,
  buildMonthScheduleList,
  cleanupGameServiceTestState,
  mockGameList,
  mockLiveGameWithoutCache,
  mockScheduleList,
  resetGameServiceTestState,
  TEST_DATE,
  TEST_GAME_ID,
  TEST_NEXT_DATE
} from './gameServiceTestSupport.js'

describe('monthScheduleSource', () => {
  const tempDirs: string[] = []

  beforeEach(() => {
    resetGameServiceTestState()
  })

  afterEach(() => {
    cleanupGameServiceTestState(tempDirs)
  })

  it('normalizes schedule-only games when the requested day GameList is empty', async () => {
    const { nextGameId, scheduleList } = buildMonthScheduleList()
    mockScheduleList.mockResolvedValue(scheduleList)
    mockGameList.mockImplementation(async (date) => (
      date === TEST_DATE ? { game: [] } : buildMonthGameList(date, nextGameId)
    ))

    const result = await loadKboMonthGameSource(TEST_DATE)

    expect(mockGameList).toHaveBeenCalledWith(TEST_DATE)
    expect(mockGameList).toHaveBeenCalledWith(TEST_NEXT_DATE)
    expect(result.requestedGameList.game).toEqual([])
    expect(result.scheduleGames.map((game) => game.date)).toEqual([TEST_DATE, TEST_NEXT_DATE])
    expect(result.normalizedGames.map((game) => game.gameId)).toEqual([TEST_GAME_ID, nextGameId])
    expect(result.normalizedGames.find((game) => game.gameId === TEST_GAME_ID)).toMatchObject({
      date: TEST_DATE,
      status: 'scheduled',
      venue: '잠실'
    })
  })

  describe('during a live day', () => {
    const { nextGameId, scheduleList } = buildMonthScheduleList()
    const liveGameList = { game: [{ ...buildMonthGameList(TEST_NEXT_DATE, nextGameId).game[0], GAME_STATE_SC: '2', GAME_INN_NO: 5 }] }

    beforeEach(() => {
      vi.useFakeTimers({ toFake: ['Date'], now: new Date(`${TEST_NEXT_DATE.replace(/(....)(..)(..)/, '$1-$2-$3')}T10:00:00Z`) })
      mockLiveGameWithoutCache()
      mockScheduleList.mockResolvedValue(scheduleList)
      mockGameList.mockImplementation(async (date) => (
        date === TEST_NEXT_DATE ? liveGameList : buildMonthGameList(date, nextGameId)
      ))
    })

    afterEach(() => {
      vi.useRealTimers()
    })

    it('refetches only the live day', async () => {
      await getTodayGames(TEST_NEXT_DATE)
      await getTodayGames(TEST_NEXT_DATE)
      await getTodayGames(TEST_NEXT_DATE)

      const requested = mockGameList.mock.calls.map(([date]) => date)
      expect(requested.filter((date) => date === TEST_NEXT_DATE)).toHaveLength(3)
      expect(requested.filter((date) => date === TEST_DATE)).toHaveLength(1)
      expect(mockScheduleList).toHaveBeenCalledTimes(1)
    })

    it('keeps the live score when another day fails, and waits before asking again', async () => {
      mockGameList.mockImplementation(async (date) => {
        if (date === TEST_NEXT_DATE) return liveGameList
        throw new Error('source down')
      })

      const first = await getTodayGames(TEST_NEXT_DATE)
      await getTodayGames(TEST_NEXT_DATE)

      expect(first.games.map((game) => [game.gameId, game.status])).toEqual([
        [TEST_GAME_ID, 'unknown'],
        [nextGameId, 'live']
      ])
      expect(mockGameList.mock.calls.filter(([date]) => date === TEST_DATE)).toHaveLength(1)
    })

    it('keeps the last list of a day that later fails', async () => {
      await getTodayGames(TEST_NEXT_DATE)
      vi.setSystemTime(Date.now() + 7 * 60 * 60 * 1000)
      mockGameList.mockImplementation(async (date) => {
        if (date === TEST_NEXT_DATE) return liveGameList
        throw new Error('source down')
      })

      const result = await getTodayGames(TEST_NEXT_DATE)

      expect(result.games[0]).toMatchObject({ gameId: TEST_GAME_ID, status: 'final', score: { away: 3, home: 5 } })
    })

    it('stops reusing a live list once the stale limit passes', async () => {
      const statusOfLiveDay = async () => (await loadKboMonthGameSource(TEST_DATE)).normalizedGames
        .find((game) => game.gameId === nextGameId)?.status
      expect(await statusOfLiveDay()).toBe('live')
      mockGameList.mockImplementation(async (date) => {
        if (date === TEST_NEXT_DATE) throw new Error('source down')
        return buildMonthGameList(date, nextGameId)
      })

      vi.setSystemTime(Date.now() + 9 * 60 * 1000)
      expect(await statusOfLiveDay()).toBe('live')

      vi.setSystemTime(Date.now() + 2 * 60 * 1000)
      expect(await statusOfLiveDay()).toBe('unknown')
    })

    it('still serves the requested day when the schedule fails', async () => {
      mockScheduleList.mockRejectedValue(new Error('source down'))

      const result = await getTodayGames(TEST_NEXT_DATE)

      expect(result.games.map((game) => game.gameId)).toEqual([nextGameId])
    })
  })
})
