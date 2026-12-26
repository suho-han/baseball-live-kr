import { fetchKboGameDate, fetchKboGameList, fetchKboScheduleList } from '../clients/kboClient.js'
import { mapGame, mapScheduledGame } from '../mappers/gameMapper.js'
import { mapScheduleGames } from '../mappers/scheduleMapper.js'
import type { RawKboGameDateResponse } from '../dto/kboGameDate.dto.js'
import type { RawKboGameListResponse } from '../dto/kboGameList.dto.js'
import type { RawKboScheduleListResponse } from '../dto/kboScheduleList.dto.js'
import type { NormalizedGame } from '../models/normalizedGame.js'
import type { ScheduleGameInfo } from '../mappers/scheduleMapper.js'
import { gameIdleTtlSeconds, gameLiveTtlSeconds } from '../config/runtimeConfig.js'
import { mapStatus } from '../mappers/statusMapper.js'
import { toKboDate } from '../utils/date.js'
import { SourceCache } from './sourceCache.js'

const MINUTE_MS = 60_000
const HOUR_MS = 60 * MINUTE_MS

function gameListTtlMs(date: string, gameList: RawKboGameListResponse): number {
  const statuses = gameList.game.map((game) => mapStatus(game))
  if (statuses.includes('live')) {
    return gameLiveTtlSeconds() * 1000
  }

  const today = toKboDate()
  if (date === today) {
    return gameIdleTtlSeconds() * 1000
  }

  if (date > today) {
    return 30 * MINUTE_MS
  }

  const isSettled = statuses.every((status) => status === 'final' || status === 'cancelled')
  return isSettled ? 6 * HOUR_MS : 10 * MINUTE_MS
}

const gameDateCache = new SourceCache<RawKboGameDateResponse>(100, () => 10 * MINUTE_MS)
const scheduleCache = new SourceCache<RawKboScheduleListResponse>(
  40,
  (month) => (month < toKboDate().slice(0, 6) ? 6 * HOUR_MS : 10 * MINUTE_MS)
)
const gameListCache = new SourceCache<RawKboGameListResponse>(400, gameListTtlMs)

export interface MonthGameListSource {
  readonly date: string
  readonly gameList: RawKboGameListResponse
}

export interface KboMonthGameSource {
  readonly gameDate: RawKboGameDateResponse | null
  readonly requestedGameList: RawKboGameListResponse
  readonly gameLists: readonly MonthGameListSource[]
  readonly scheduleList: RawKboScheduleListResponse
  readonly scheduleGames: readonly ScheduleGameInfo[]
  readonly normalizedGames: readonly NormalizedGame[]
}

function sortGames(games: Iterable<NormalizedGame>): NormalizedGame[] {
  return [...games].sort((lhs, rhs) => {
    const lhsStart = lhs.startTime ?? lhs.date
    const rhsStart = rhs.startTime ?? rhs.date
    if (lhsStart !== rhsStart) {
      return lhsStart.localeCompare(rhsStart)
    }

    return lhs.gameId.localeCompare(rhs.gameId)
  })
}

/**
 * Only the requested day has to load. The rest of the month comes from the cache when it can,
 * and a day that fails falls back to its last list or to the schedule.
 */
export async function loadKboMonthGameSource(kboDate: string): Promise<KboMonthGameSource> {
  const month = kboDate.slice(0, 6)
  const loadGameList = (date: string) => () => fetchKboGameList(date)
  const [gameDate, loadedSchedule, requestedGameList] = await Promise.all([
    gameDateCache.getOrStale(kboDate, () => fetchKboGameDate(kboDate)),
    scheduleCache.getOrStale(month, () => fetchKboScheduleList(month.slice(0, 4), month.slice(4, 6))),
    gameListCache.get(kboDate, loadGameList(kboDate))
  ])
  const scheduleList = loadedSchedule ?? { rows: [] }
  const scheduleGames = mapScheduleGames(scheduleList, kboDate.slice(0, 4))
    .filter((game) => game.date.startsWith(month))
  const scheduleByGameId = new Map(scheduleGames.map((game) => [game.gameId, game]))
  const dates = [...new Set([kboDate, ...scheduleGames.map((game) => game.date)])].sort()

  const gameLists: MonthGameListSource[] = []
  const unavailableDates = new Set<string>()
  const loadedLists = await Promise.all(dates.map(async (date) => ({
    date,
    gameList: date === kboDate
      ? requestedGameList
      : await gameListCache.getOrStale(date, loadGameList(date))
  })))
  for (const { date, gameList } of loadedLists) {
    if (gameList) {
      gameLists.push({ date, gameList })
    } else {
      unavailableDates.add(date)
    }
  }

  const gamesById = new Map<string, NormalizedGame>()
  for (const { gameList } of gameLists) {
    for (const game of gameList.game) {
      gamesById.set(game.G_ID, mapGame(game, scheduleByGameId.get(game.G_ID)))
    }
  }

  const today = toKboDate()
  for (const scheduleGame of scheduleGames) {
    if (gamesById.has(scheduleGame.gameId)) {
      continue
    }

    const game = mapScheduledGame(scheduleGame)
    const isResultMissing = unavailableDates.has(game.date) && game.date < today && game.status === 'scheduled'
    gamesById.set(game.gameId, isResultMissing ? { ...game, status: 'unknown' } : game)
  }

  return {
    gameDate,
    requestedGameList,
    gameLists,
    scheduleList,
    scheduleGames,
    normalizedGames: sortGames(gamesById.values())
  }
}

export function clearMonthScheduleSourceCacheForTests(): void {
  gameDateCache.clear()
  scheduleCache.clear()
  gameListCache.clear()
}
