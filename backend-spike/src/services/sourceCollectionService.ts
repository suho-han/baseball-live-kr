import { fetchKboGameList, fetchKboScheduleList, fetchKboTeamRankDailyPage } from '../clients/kboClient.js'
import { isDatabaseDisabled } from '../db/database.js'
import type { RawKboScheduleListResponse } from '../dto/kboScheduleList.dto.js'
import { mapGame, mapScheduledGame } from '../mappers/gameMapper.js'
import {
  parseBattingLeaders,
  parseKoreanBattingDetailStats,
  parseKoreanPitchingBasicStats,
  parseKoreanPitchingDetailStats,
  parseKoreanPlayerNameMap,
  parsePitchingLeaders
} from '../mappers/playerLeaderMapper.js'
import { mapScheduleGames } from '../mappers/scheduleMapper.js'
import { parseKboTeamRankDaily } from '../mappers/teamRankMapper.js'
import type { NormalizedGame } from '../models/normalizedGame.js'
import { fetchTextWithTimeout, requireKoreanPlayerNames, type FetchedText } from '../records/sourceCollectionUtils.js'
import {
  hasSuccessfulCollectionDay,
  recordCollectionDayStat
} from '../repositories/collectionDayStatRepository.js'
import { upsertGameSnapshots } from '../repositories/gameSnapshotRepository.js'
import { upsertBattingSeasonRecords, upsertPitchingSeasonRecords } from '../repositories/playerRecordRepository.js'
import { saveRawSource } from '../repositories/rawSourceRepository.js'
import { upsertTeamSeasonRecords } from '../repositories/teamRecordRepository.js'
import { toKboDate } from '../utils/date.js'
import { enrichTeamRecords, teamRecordsById } from './teamRecordEnrichment.js'

export const DEFAULT_REQUEST_DELAY_MS = 1_500

type PlayerRecordKind = 'batting' | 'pitching'

const PLAYER_RECORD_KINDS: readonly PlayerRecordKind[] = ['batting', 'pitching']
const PLAYER_URLS: Record<PlayerRecordKind, string> = {
  batting: 'https://eng.koreabaseball.com/stats/battingLeaders.aspx',
  pitching: 'https://eng.koreabaseball.com/stats/pitchingLeaders.aspx'
}
const KOREAN_PLAYER_URLS: Record<PlayerRecordKind, string> = {
  batting: 'https://www.koreabaseball.com/Record/Player/HitterBasic/Basic1.aspx',
  pitching: 'https://www.koreabaseball.com/Record/Player/PitcherBasic/Basic1.aspx'
}
const KOREAN_PLAYER_DETAIL_URLS: Record<PlayerRecordKind, string> = {
  batting: 'https://www.koreabaseball.com/Record/Player/HitterBasic/Basic2.aspx',
  pitching: 'https://www.koreabaseball.com/Record/Player/PitcherBasic/Detail2.aspx'
}
const PLAYER_FETCH_TIMEOUT_MS = 15_000
const PLAYER_FETCH_RETRIES = 2
const PLAYER_FETCH_RETRY_DELAY_MS = 500

export interface RequestThrottleOptions {
  readonly wait?: (ms: number) => Promise<void>
  readonly clock?: () => number
}

function waitMilliseconds(ms: number): Promise<void> {
  if (ms <= 0) {
    return Promise.resolve()
  }

  return new Promise((resolve) => setTimeout(resolve, ms))
}

/** Spaces out remote calls by measuring from the end of one call to the start of the next. */
export class RequestThrottle {
  private readonly wait: (ms: number) => Promise<void>
  private readonly clock: () => number
  private lastCompletedAt: number | null = null

  constructor(private readonly delayMs: number, options: RequestThrottleOptions = {}) {
    this.wait = options.wait ?? waitMilliseconds
    this.clock = options.clock ?? (() => Date.now())
  }

  async run<T>(task: () => Promise<T>): Promise<T> {
    const delay = Number.isFinite(this.delayMs) ? Math.max(0, this.delayMs) : 0
    if (this.lastCompletedAt !== null && delay > 0) {
      const remaining = delay - (this.clock() - this.lastCompletedAt)
      if (remaining > 0) {
        await this.wait(remaining)
      }
    }

    try {
      return await task()
    } finally {
      this.lastCompletedAt = this.clock()
    }
  }
}

export interface DailyCollectionSummary {
  readonly date: string
  readonly startedAt: string
  readonly finishedAt: string
  readonly durationMs: number
  readonly requestCount: number
  readonly scheduleGames: number
  readonly gameListGames: number
  readonly games: number
  readonly snapshots: number
  readonly teamRecords: number
  readonly statuses: Record<string, number>
}

export interface DailyCollectionFailure {
  readonly date: string
  readonly startedAt: string
  readonly finishedAt: string
  readonly durationMs: number
  readonly requestCount: number
  readonly error: string
}

export interface PlayerRecordCollectionSummary {
  readonly date: string
  readonly batting: number
  readonly pitching: number
  readonly koreanNameCandidates: Record<PlayerRecordKind, number>
  readonly koreanDetailStats: Record<PlayerRecordKind, number>
}

export interface SourceCollectionTotals {
  readonly requestedDates: number
  readonly collectedDates: number
  readonly skippedDates: number
  readonly failedDates: number
  readonly scheduleGames: number
  readonly gameListGames: number
  readonly games: number
  readonly snapshots: number
  readonly teamRecords: number
  readonly statuses: Record<string, number>
}

export interface SourceCollectionRunSummary {
  readonly startedAt: string
  readonly finishedAt: string
  readonly durationMs: number
  readonly requestCount: number
  readonly requestedDates: string[]
  readonly skippedDates: string[]
  readonly dates: DailyCollectionSummary[]
  readonly failures: DailyCollectionFailure[]
  readonly totals: SourceCollectionTotals
  readonly playerRecords: PlayerRecordCollectionSummary | null
  readonly playerRecordsError: string | null
  readonly databaseDisabled: boolean
}

export interface CollectionPlan {
  readonly requestedDates: string[]
  readonly skippedDates: string[]
  readonly pendingDates: string[]
}

export type CollectionProgressEvent =
  | { readonly type: 'date', readonly summary: DailyCollectionSummary }
  | { readonly type: 'dateFailed', readonly failure: DailyCollectionFailure }
  | { readonly type: 'dateSkipped', readonly date: string }
  | { readonly type: 'playerRecords', readonly summary: PlayerRecordCollectionSummary }
  | { readonly type: 'playerRecordsFailed', readonly error: string }

export interface SourceCollectionOptions {
  readonly delayMs?: number
  readonly includePlayerRecords?: boolean
  readonly playerRecordDate?: string
  readonly skipCollected?: boolean
  readonly wait?: (ms: number) => Promise<void>
  readonly now?: () => Date
  readonly onPlan?: (plan: CollectionPlan) => void
  readonly onProgress?: (event: CollectionProgressEvent) => void
}

interface CollectContext {
  readonly throttle: RequestThrottle
  readonly scheduleByMonth: Map<string, RawKboScheduleListResponse>
  readonly now: () => Date
  requestCount: number
}

interface PlayerPageRequest {
  readonly url: string
  readonly referer: string
  readonly source: string
  readonly endpoint: string
  readonly requestKey: string
}

function createContext(options: SourceCollectionOptions): CollectContext {
  return {
    throttle: new RequestThrottle(options.delayMs ?? DEFAULT_REQUEST_DELAY_MS, { wait: options.wait }),
    scheduleByMonth: new Map(),
    now: options.now ?? (() => new Date()),
    requestCount: 0
  }
}

function errorMessage(error: unknown): string {
  return error instanceof Error ? error.message : String(error)
}

/** Counts one logical remote request and applies the configured spacing before it starts. */
async function remoteRequest<T>(context: CollectContext, task: () => Promise<T>): Promise<T> {
  context.requestCount += 1
  return context.throttle.run(task)
}

function countByStatus(games: readonly NormalizedGame[]): Record<string, number> {
  return games.reduce<Record<string, number>>((counts, game) => {
    counts[game.status] = (counts[game.status] ?? 0) + 1
    return counts
  }, {})
}

function sortGames(games: readonly NormalizedGame[]): NormalizedGame[] {
  return [...games].sort((lhs, rhs) => {
    const lhsStart = lhs.startTime ?? lhs.date
    const rhsStart = rhs.startTime ?? rhs.date
    if (lhsStart !== rhsStart) {
      return lhsStart.localeCompare(rhsStart)
    }

    return lhs.gameId.localeCompare(rhs.gameId)
  })
}

async function fetchMonthlySchedule(
  context: CollectContext,
  year: string,
  month: string
): Promise<RawKboScheduleListResponse> {
  const key = `${year}${month}`
  const cached = context.scheduleByMonth.get(key)
  if (cached) {
    return cached
  }

  const schedule = await remoteRequest(context, () => fetchKboScheduleList(year, month))
  context.scheduleByMonth.set(key, schedule)
  return schedule
}

type DailyCollectionData = Pick<
  DailyCollectionSummary,
  'date' | 'scheduleGames' | 'gameListGames' | 'games' | 'snapshots' | 'teamRecords' | 'statuses'
>

async function collectDayCore(kboDate: string, context: CollectContext): Promise<DailyCollectionData> {
  const currentDate = context.now()
  const year = kboDate.slice(0, 4)
  const month = kboDate.slice(4, 6)

  const scheduleList = await fetchMonthlySchedule(context, year, month)
  const gameList = await remoteRequest(context, () => fetchKboGameList(kboDate))
  const standingsHtml = await remoteRequest(context, () => fetchKboTeamRankDailyPage(kboDate))

  const scheduleGames = mapScheduleGames(scheduleList, year)
    .filter((game) => game.date === kboDate)
  const scheduleByGameId = new Map(scheduleGames.map((game) => [game.gameId, game]))
  const gamesById = new Map<string, NormalizedGame>()

  for (const raw of gameList.game) {
    const game = mapGame(raw, scheduleByGameId.get(raw.G_ID), { now: currentDate })
    if (game.date === kboDate) {
      gamesById.set(game.gameId, game)
    }
  }

  for (const scheduleGame of scheduleGames) {
    if (!gamesById.has(scheduleGame.gameId)) {
      gamesById.set(scheduleGame.gameId, mapScheduledGame(scheduleGame, { now: currentDate }))
    }
  }

  const standings = parseKboTeamRankDaily(standingsHtml)
  const recordsByTeamId = teamRecordsById(standings)
  const games = sortGames(
    [...gamesById.values()].map((game) => enrichTeamRecords(game, recordsByTeamId))
  )

  upsertTeamSeasonRecords(kboDate, standings)
  upsertGameSnapshots(kboDate, games)

  return {
    date: kboDate,
    scheduleGames: scheduleGames.length,
    gameListGames: gameList.game.length,
    games: games.length,
    snapshots: games.length,
    teamRecords: standings.length,
    statuses: countByStatus(games)
  }
}

type DayOutcome =
  | { readonly status: 'succeeded', readonly summary: DailyCollectionSummary }
  | { readonly status: 'failed', readonly failure: DailyCollectionFailure }

async function runDay(dateInput: string, context: CollectContext): Promise<DayOutcome> {
  const startedDate = context.now()
  const startedAt = startedDate.toISOString()
  const kboDate = toKboDate(dateInput, startedDate)
  const requestCountBefore = context.requestCount

  try {
    const data = await collectDayCore(kboDate, context)
    const finishedDate = context.now()
    const summary: DailyCollectionSummary = {
      ...data,
      startedAt,
      finishedAt: finishedDate.toISOString(),
      durationMs: Math.max(0, finishedDate.getTime() - startedDate.getTime()),
      requestCount: context.requestCount - requestCountBefore
    }
    recordCollectionDayStat({
      date: summary.date,
      status: 'succeeded',
      collectedAt: summary.finishedAt,
      durationMs: summary.durationMs,
      requestCount: summary.requestCount,
      scheduleGames: summary.scheduleGames,
      gameListGames: summary.gameListGames,
      games: summary.games,
      snapshots: summary.snapshots,
      teamRecords: summary.teamRecords,
      statuses: summary.statuses,
      errorMessage: null
    })
    return { status: 'succeeded', summary }
  } catch (error) {
    const finishedDate = context.now()
    const failure: DailyCollectionFailure = {
      date: kboDate,
      startedAt,
      finishedAt: finishedDate.toISOString(),
      durationMs: Math.max(0, finishedDate.getTime() - startedDate.getTime()),
      requestCount: context.requestCount - requestCountBefore,
      error: errorMessage(error)
    }
    try {
      recordCollectionDayStat({
        date: failure.date,
        status: 'failed',
        collectedAt: failure.finishedAt,
        durationMs: failure.durationMs,
        requestCount: failure.requestCount,
        scheduleGames: 0,
        gameListGames: 0,
        games: 0,
        snapshots: 0,
        teamRecords: 0,
        statuses: {},
        errorMessage: failure.error
      })
    } catch {
      // The source error is the useful one; keep it even if the stats write fails.
    }
    return { status: 'failed', failure }
  }
}

async function fetchPlayerPage(context: CollectContext, request: PlayerPageRequest): Promise<FetchedText> {
  const fetched = await remoteRequest(context, () => fetchTextWithTimeout(
    request.url,
    {
      headers: {
        'User-Agent': 'Mozilla/5.0',
        Accept: 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        Referer: request.referer
      }
    },
    {
      timeoutMs: PLAYER_FETCH_TIMEOUT_MS,
      retries: PLAYER_FETCH_RETRIES,
      retryDelayMs: PLAYER_FETCH_RETRY_DELAY_MS
    }
  ))

  saveRawSource({
    source: request.source,
    endpoint: request.endpoint,
    requestKey: request.requestKey,
    statusCode: fetched.statusCode,
    body: fetched.body,
    fetchedAt: fetched.fetchedAt
  })

  if (fetched.statusCode < 200 || fetched.statusCode >= 300) {
    throw new Error(`${request.endpoint} source returned HTTP ${fetched.statusCode}`)
  }

  return fetched
}

async function collectPlayerRecords(
  dateInput: string,
  context: CollectContext
): Promise<PlayerRecordCollectionSummary> {
  const recordDate = toKboDate(dateInput, context.now())
  const leaders = new Map<PlayerRecordKind, FetchedText>()
  const koreanNames = new Map<PlayerRecordKind, Map<string, string>>()
  const koreanPitchingBasicStats = new Map<string, unknown>()
  const koreanDetailStats = new Map<PlayerRecordKind, Map<string, unknown>>()

  for (const kind of PLAYER_RECORD_KINDS) {
    leaders.set(kind, await fetchPlayerPage(context, {
      url: PLAYER_URLS[kind],
      referer: 'https://eng.koreabaseball.com/stats/',
      source: 'kbo-official-eng',
      endpoint: kind === 'batting' ? 'BattingLeaders' : 'PitchingLeaders',
      requestKey: `kind=${kind}`
    }))
  }

  for (const kind of PLAYER_RECORD_KINDS) {
    const fetched = await fetchPlayerPage(context, {
      url: KOREAN_PLAYER_URLS[kind],
      referer: 'https://www.koreabaseball.com/Record/Player/',
      source: 'kbo-official-kr',
      endpoint: kind === 'batting' ? 'HitterBasic' : 'PitcherBasic',
      requestKey: `kind=${kind}`
    })
    koreanNames.set(kind, parseKoreanPlayerNameMap(fetched.body))
    if (kind === 'pitching') {
      for (const [playerId, stats] of parseKoreanPitchingBasicStats(fetched.body)) {
        koreanPitchingBasicStats.set(playerId, stats)
      }
    }
  }

  for (const kind of PLAYER_RECORD_KINDS) {
    const fetched = await fetchPlayerPage(context, {
      url: KOREAN_PLAYER_DETAIL_URLS[kind],
      referer: 'https://www.koreabaseball.com/Record/Player/',
      source: 'kbo-official-kr',
      endpoint: kind === 'batting' ? 'HitterBasic2' : 'PitcherDetail2',
      requestKey: `kind=${kind}`
    })
    koreanDetailStats.set(kind, new Map(
      kind === 'batting'
        ? parseKoreanBattingDetailStats(fetched.body)
        : parseKoreanPitchingDetailStats(fetched.body)
    ))
  }

  const battingNames = koreanNames.get('batting') ?? new Map<string, string>()
  const battingLocalized = requireKoreanPlayerNames(
    parseBattingLeaders(leaders.get('batting')!.body),
    battingNames,
    'batting'
  )
  const battingDetails = koreanDetailStats.get('batting') ?? new Map<string, unknown>()
  const battingRecords = battingLocalized.map((record) => ({
    ...record,
    ...(battingDetails.get(record.playerId) as object | undefined)
  }))
  upsertBattingSeasonRecords(recordDate, battingRecords)

  const pitchingNames = koreanNames.get('pitching') ?? new Map<string, string>()
  const pitchingLocalized = requireKoreanPlayerNames(
    parsePitchingLeaders(leaders.get('pitching')!.body),
    pitchingNames,
    'pitching'
  )
  const pitchingDetails = koreanDetailStats.get('pitching') ?? new Map<string, unknown>()
  const pitchingRecords = pitchingLocalized.map((record) => ({
    ...record,
    ...(koreanPitchingBasicStats.get(record.playerId) as object | undefined),
    ...(pitchingDetails.get(record.playerId) as object | undefined)
  }))
  upsertPitchingSeasonRecords(recordDate, pitchingRecords)

  return {
    date: recordDate,
    batting: battingRecords.length,
    pitching: pitchingRecords.length,
    koreanNameCandidates: {
      batting: battingNames.size,
      pitching: pitchingNames.size
    },
    koreanDetailStats: {
      batting: (koreanDetailStats.get('batting') ?? new Map()).size,
      pitching: (koreanDetailStats.get('pitching') ?? new Map()).size
    }
  }
}

function buildTotals(
  requestedDates: readonly string[],
  skippedDates: readonly string[],
  dates: readonly DailyCollectionSummary[],
  failures: readonly DailyCollectionFailure[]
): SourceCollectionTotals {
  const statuses: Record<string, number> = {}
  let scheduleGames = 0
  let gameListGames = 0
  let games = 0
  let snapshots = 0
  let teamRecords = 0

  for (const summary of dates) {
    scheduleGames += summary.scheduleGames
    gameListGames += summary.gameListGames
    games += summary.games
    snapshots += summary.snapshots
    teamRecords += summary.teamRecords
    for (const [status, count] of Object.entries(summary.statuses)) {
      statuses[status] = (statuses[status] ?? 0) + count
    }
  }

  return {
    requestedDates: requestedDates.length,
    collectedDates: dates.length,
    skippedDates: skippedDates.length,
    failedDates: failures.length,
    scheduleGames,
    gameListGames,
    games,
    snapshots,
    teamRecords,
    statuses
  }
}

export async function collectDailySource(
  dateInput: string,
  options: SourceCollectionOptions = {}
): Promise<DailyCollectionSummary> {
  const context = createContext(options)
  const outcome = await runDay(dateInput, context)
  if (outcome.status === 'failed') {
    throw new Error(outcome.failure.error)
  }
  return outcome.summary
}

export async function collectSourceDates(
  dateInputs: readonly string[],
  options: SourceCollectionOptions = {}
): Promise<SourceCollectionRunSummary> {
  const context = createContext(options)
  const startedDate = context.now()
  const startedAt = startedDate.toISOString()
  const requestedDates = [...new Set(dateInputs.map((dateInput) => toKboDate(dateInput, startedDate)))]
  const skipCollected = options.skipCollected === true
  const skippedDates = skipCollected
    ? requestedDates.filter((date) => hasSuccessfulCollectionDay(date))
    : []
  const skippedSet = new Set(skippedDates)
  const pendingDates = requestedDates.filter((date) => !skippedSet.has(date))

  options.onPlan?.({ requestedDates, skippedDates, pendingDates })
  for (const date of skippedDates) {
    options.onProgress?.({ type: 'dateSkipped', date })
  }

  const dates: DailyCollectionSummary[] = []
  const failures: DailyCollectionFailure[] = []
  for (const date of pendingDates) {
    const outcome = await runDay(date, context)
    if (outcome.status === 'succeeded') {
      dates.push(outcome.summary)
      options.onProgress?.({ type: 'date', summary: outcome.summary })
    } else {
      failures.push(outcome.failure)
      options.onProgress?.({ type: 'dateFailed', failure: outcome.failure })
    }
  }

  let playerRecords: PlayerRecordCollectionSummary | null = null
  let playerRecordsError: string | null = null
  if (options.includePlayerRecords) {
    const recordDate = toKboDate(
      options.playerRecordDate ?? pendingDates.at(-1) ?? requestedDates.at(-1) ?? toKboDate(undefined, context.now()),
      context.now()
    )
    try {
      playerRecords = await collectPlayerRecords(recordDate, context)
      options.onProgress?.({ type: 'playerRecords', summary: playerRecords })
    } catch (error) {
      playerRecordsError = errorMessage(error)
      options.onProgress?.({ type: 'playerRecordsFailed', error: playerRecordsError })
    }
  }

  const finishedDate = context.now()
  return {
    startedAt,
    finishedAt: finishedDate.toISOString(),
    durationMs: Math.max(0, finishedDate.getTime() - startedDate.getTime()),
    requestCount: context.requestCount,
    requestedDates,
    skippedDates,
    dates,
    failures,
    totals: buildTotals(requestedDates, skippedDates, dates, failures),
    playerRecords,
    playerRecordsError,
    databaseDisabled: isDatabaseDisabled()
  }
}
