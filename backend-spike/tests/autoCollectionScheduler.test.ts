import { mkdtempSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

import { loadAutoCollectionConfig, type AutoCollectionConfig } from '../src/config/autoCollectionConfig.js'
import { closeDatabase } from '../src/db/database.js'
import {
  hasSuccessfulCollectionDay,
  listRecentCollectionDayStats,
  recordCollectionDayStat
} from '../src/repositories/collectionDayStatRepository.js'
import {
  hasSuccessfulCollectionRun,
  listRecentCollectionRuns,
  recordCollectionRun
} from '../src/repositories/collectionRunRepository.js'
import {
  AUTO_DAILY_KIND,
  MAX_AUTO_COLLECT_FAILED_ATTEMPTS,
  AutoCollectionScheduler,
  autoDailyRunKey,
  nextKstRunAt,
  previousKboDateAt,
  previousKboDateWindowAt,
  type AutoCollectionLogger
} from '../src/services/autoCollectionScheduler.js'
import type {
  DailyCollectionFailure,
  DailyCollectionSummary,
  PlayerRecordCollectionSummary,
  SourceCollectionRunSummary
} from '../src/services/sourceCollectionService.js'

const BASE_CONFIG: AutoCollectionConfig = {
  enabled: true,
  hourKst: 2,
  minuteKst: 10,
  requestDelayMs: 5,
  retryDelayMs: 60_000,
  initialDelayMs: 1_000,
  windowDays: 7,
  includePlayerRecords: false
}

const WINDOW_DATES = [
  '20260607',
  '20260608',
  '20260609',
  '20260610',
  '20260611',
  '20260612',
  '20260613'
]

const DAILY_SUMMARY: DailyCollectionSummary = {
  date: '20260613',
  startedAt: '2026-06-13T15:00:00.000Z',
  finishedAt: '2026-06-13T15:00:01.000Z',
  durationMs: 1_000,
  requestCount: 3,
  scheduleGames: 1,
  gameListGames: 1,
  games: 1,
  snapshots: 1,
  teamRecords: 2,
  statuses: { final: 1 }
}

const PLAYER_RECORDS: PlayerRecordCollectionSummary = {
  date: '20260613',
  batting: 20,
  pitching: 18,
  koreanNameCandidates: { batting: 20, pitching: 18 },
  koreanDetailStats: { batting: 20, pitching: 18 }
}

const SUMMARY: SourceCollectionRunSummary = {
  startedAt: '2026-06-13T15:00:00.000Z',
  finishedAt: '2026-06-13T15:00:05.000Z',
  durationMs: 5_000,
  requestCount: 9,
  requestedDates: WINDOW_DATES,
  skippedDates: WINDOW_DATES.slice(0, -1),
  dates: [DAILY_SUMMARY],
  failures: [],
  totals: {
    requestedDates: 7,
    collectedDates: 1,
    skippedDates: 6,
    failedDates: 0,
    scheduleGames: 1,
    gameListGames: 1,
    games: 1,
    snapshots: 1,
    teamRecords: 2,
    statuses: { final: 1 }
  },
  playerRecords: PLAYER_RECORDS,
  playerRecordsError: null,
  databaseDisabled: false
}

const NOOP_LOGGER: AutoCollectionLogger = {
  info: () => {},
  warn: () => {},
  error: () => {}
}

interface ScheduledTimer {
  readonly callback: () => void
  readonly delayMs: number
  readonly timer: ReturnType<typeof setTimeout>
}

function createTimers() {
  const timers: ScheduledTimer[] = []
  const setTimer = vi.fn((callback: () => void, delayMs: number) => {
    const timer = { unref: () => {} } as unknown as ReturnType<typeof setTimeout>
    timers.push({ callback, delayMs, timer })
    return timer
  })
  const clearTimer = vi.fn()
  return { timers, setTimer, clearTimer }
}

async function flushAsync(): Promise<void> {
  await new Promise((resolve) => setImmediate(resolve))
}

describe('autoCollectionScheduler', () => {
  const tempDirs: string[] = []

  beforeEach(() => {
    delete process.env.BASEBALL_LIVE_KR_DB_ENABLED
    delete process.env.BASEBALL_LIVE_KR_DB_PATH
    delete process.env.BASEBALL_LIVE_KR_DB_DISABLED
    delete process.env.BASEBALL_LIVE_KR_AUTO_COLLECT_ENABLED
    delete process.env.BASEBALL_LIVE_KR_AUTO_COLLECT_WINDOW_DAYS
  })

  afterEach(() => {
    closeDatabase()
    delete process.env.BASEBALL_LIVE_KR_DB_ENABLED
    delete process.env.BASEBALL_LIVE_KR_DB_PATH
    delete process.env.BASEBALL_LIVE_KR_DB_DISABLED
    delete process.env.BASEBALL_LIVE_KR_AUTO_COLLECT_ENABLED
    delete process.env.BASEBALL_LIVE_KR_AUTO_COLLECT_WINDOW_DAYS
    for (const dir of tempDirs.splice(0)) {
      rmSync(dir, { recursive: true, force: true })
    }
  })

  it('uses the previous KST date and computes the 7-day window and next KST run time', () => {
    expect(previousKboDateAt(new Date('2026-06-13T14:59:59.000Z'))).toBe('20260612')
    expect(previousKboDateAt(new Date('2026-06-13T15:00:00.000Z'))).toBe('20260613')
    expect(previousKboDateWindowAt(new Date('2026-06-13T15:00:00.000Z'), 7)).toEqual(WINDOW_DATES)
    expect(previousKboDateWindowAt(new Date('2026-03-02T15:00:00.000Z'), 7)).toEqual([
      '20260224',
      '20260225',
      '20260226',
      '20260227',
      '20260228',
      '20260301',
      '20260302'
    ])
    expect(nextKstRunAt(new Date('2026-06-13T15:00:00.000Z'), 2, 10).toISOString())
      .toBe('2026-06-13T17:10:00.000Z')
    expect(nextKstRunAt(new Date('2026-06-13T17:10:00.000Z'), 2, 10).toISOString())
      .toBe('2026-06-14T17:10:00.000Z')
  })

  it('collects the trailing week once on start, records the result, and arms the next KST run', async () => {
    process.env.BASEBALL_LIVE_KR_DB_ENABLED = '1'
    let timer = new Date('2026-06-13T15:00:00.000Z')
    const { timers, setTimer, clearTimer } = createTimers()
    const collect = vi.fn(async () => SUMMARY)
    const recordRun = vi.fn()
    const scheduler = new AutoCollectionScheduler({
      config: BASE_CONFIG,
      log: NOOP_LOGGER,
      now: () => timer,
      collect: collect as unknown as typeof import('../src/services/sourceCollectionService.js').collectSourceDates,
      hasRun: () => false,
      recordRun,
      setTimer,
      clearTimer
    })

    scheduler.start()
    expect(setTimer).toHaveBeenCalledTimes(1)
    expect(timers[0].delayMs).toBe(1_000)

    timers[0].callback()
    await flushAsync()

    expect(collect).toHaveBeenCalledTimes(1)
    expect(collect).toHaveBeenCalledWith(WINDOW_DATES, expect.objectContaining({
      delayMs: 5,
      includePlayerRecords: false,
      playerRecordDate: '20260613',
      skipCollected: true
    }))
    expect(recordRun).toHaveBeenCalledWith(expect.objectContaining({
      runKey: autoDailyRunKey('20260613'),
      kind: AUTO_DAILY_KIND,
      targetDate: '20260613',
      status: 'succeeded',
      summary: {
        ...SUMMARY,
        fromDate: '20260607',
        toDate: '20260613',
        windowDays: 7,
        error: null
      }
    }))
    expect(setTimer).toHaveBeenCalledTimes(2)
    expect(timers[1].delayMs).toBe(7_800_000)
    scheduler.stop()
  })

  it('logs plan, progress, and the aggregate summary for scheduled runs', async () => {
    process.env.BASEBALL_LIVE_KR_DB_ENABLED = '1'
    const log: AutoCollectionLogger = {
      info: vi.fn(),
      warn: vi.fn(),
      error: vi.fn()
    }
    const recordRun = vi.fn()
    const collect = vi.fn(async (
      dates: readonly string[],
      options?: Parameters<typeof import('../src/services/sourceCollectionService.js').collectSourceDates>[1]
    ) => {
      options?.onPlan?.({
        requestedDates: [...dates],
        skippedDates: WINDOW_DATES.slice(0, -1),
        pendingDates: [WINDOW_DATES.at(-1)!]
      })
      options?.onProgress?.({ type: 'dateSkipped', date: WINDOW_DATES[0]! })
      options?.onProgress?.({ type: 'date', summary: DAILY_SUMMARY })
      options?.onProgress?.({ type: 'playerRecords', summary: PLAYER_RECORDS })
      return SUMMARY
    })
    const scheduler = new AutoCollectionScheduler({
      config: BASE_CONFIG,
      log,
      now: () => new Date('2026-06-13T15:00:00.000Z'),
      collect: collect as unknown as typeof import('../src/services/sourceCollectionService.js').collectSourceDates,
      hasRun: () => false,
      recordRun,
      ...createTimers()
    })

    await scheduler.runOnce()

    const runKey = autoDailyRunKey('20260613')
    expect(log.info).toHaveBeenCalledWith(expect.objectContaining({
      runKey,
      fromDate: '20260607',
      toDate: '20260613',
      windowDays: 7
    }), 'auto source collection started')
    expect(log.info).toHaveBeenCalledWith(expect.objectContaining({
      runKey,
      requestedDates: WINDOW_DATES,
      pendingDates: ['20260613'],
      skippedDates: WINDOW_DATES.slice(0, -1)
    }), 'auto source collection plan')
    expect(log.info).toHaveBeenCalledWith(expect.objectContaining({
      runKey,
      date: '20260613',
      games: 1,
      snapshots: 1,
      teamRecords: 2,
      statuses: { final: 1 },
      durationMs: 1_000,
      requestCount: 3,
      completedDates: 1,
      failedDates: 0
    }), 'auto source collection stored date')
    expect(log.info).toHaveBeenCalledWith(expect.objectContaining({
      runKey,
      date: '20260613',
      batting: 20,
      pitching: 18
    }), 'auto source collection stored player records')
    expect(log.info).toHaveBeenCalledWith(expect.objectContaining({
      runKey,
      fromDate: '20260607',
      toDate: '20260613',
      windowDays: 7,
      requestedDates: 7,
      collectedDates: 1,
      skippedDates: 6,
      failedDates: 0,
      games: 1,
      snapshots: 1,
      teamRecords: 2,
      statuses: { final: 1 },
      playerRecords: PLAYER_RECORDS,
      requestCount: 9,
      durationMs: 5_000
    }), 'auto source collection completed')
    expect(recordRun).toHaveBeenCalledWith(expect.objectContaining({
      runKey,
      status: 'succeeded'
    }))
  })

  it('records partial date failures with summary details', async () => {
    process.env.BASEBALL_LIVE_KR_DB_ENABLED = '1'
    const failure: DailyCollectionFailure = {
      date: '20260612',
      startedAt: '2026-06-13T15:00:00.000Z',
      finishedAt: '2026-06-13T15:00:00.200Z',
      durationMs: 200,
      requestCount: 1,
      error: 'source timeout'
    }
    const partialSummary: SourceCollectionRunSummary = {
      ...SUMMARY,
      skippedDates: WINDOW_DATES.slice(0, 5),
      failures: [failure],
      totals: {
        ...SUMMARY.totals,
        skippedDates: 5,
        failedDates: 1
      }
    }
    const log: AutoCollectionLogger = {
      info: vi.fn(),
      warn: vi.fn(),
      error: vi.fn()
    }
    const recordRun = vi.fn()
    const collect = vi.fn(async (
      _dates: readonly string[],
      options?: Parameters<typeof import('../src/services/sourceCollectionService.js').collectSourceDates>[1]
    ) => {
      options?.onProgress?.({ type: 'dateFailed', failure })
      return partialSummary
    })
    const scheduler = new AutoCollectionScheduler({
      config: BASE_CONFIG,
      log,
      now: () => new Date('2026-06-13T15:00:00.000Z'),
      collect: collect as unknown as typeof import('../src/services/sourceCollectionService.js').collectSourceDates,
      hasRun: () => false,
      recordRun,
      ...createTimers()
    })

    const result = await scheduler.runOnce()

    expect(result).toMatchObject({
      status: 'failed',
      targetDate: '20260613',
      fromDate: '20260607',
      toDate: '20260613',
      runKey: autoDailyRunKey('20260613'),
      error: 'failed dates: 20260612',
      summary: {
        fromDate: '20260607',
        toDate: '20260613',
        windowDays: 7,
        error: 'failed dates: 20260612',
        failures: [failure]
      }
    })
    expect(log.error).toHaveBeenCalledWith(expect.objectContaining({
      runKey: autoDailyRunKey('20260613'),
      date: '20260612',
      error: 'source timeout',
      failedDates: 1
    }), 'auto source collection failed date')
    expect(log.error).toHaveBeenCalledWith(expect.objectContaining({
      runKey: autoDailyRunKey('20260613'),
      error: 'failed dates: 20260612',
      failedDates: 1,
      failures: [failure]
    }), 'auto source collection completed with failures')
    expect(recordRun).toHaveBeenCalledWith(expect.objectContaining({
      runKey: autoDailyRunKey('20260613'),
      status: 'failed',
      summary: expect.objectContaining({ error: 'failed dates: 20260612' })
    }))
  })

  it('skips a window that already completed and does not write a new run', async () => {
    const { setTimer, clearTimer } = createTimers()
    const collect = vi.fn(async () => SUMMARY)
    const recordRun = vi.fn()
    const scheduler = new AutoCollectionScheduler({
      config: BASE_CONFIG,
      log: NOOP_LOGGER,
      now: () => new Date('2026-06-13T15:00:00.000Z'),
      collect: collect as unknown as typeof import('../src/services/sourceCollectionService.js').collectSourceDates,
      hasRun: (runKey) => runKey === autoDailyRunKey('20260613'),
      recordRun,
      setTimer,
      clearTimer
    })

    await expect(scheduler.runOnce()).resolves.toEqual({
      status: 'skipped',
      reason: 'already-completed',
      targetDate: '20260613',
      fromDate: '20260607',
      toDate: '20260613',
      runKey: autoDailyRunKey('20260613')
    })
    expect(collect).not.toHaveBeenCalled()
    expect(recordRun).not.toHaveBeenCalled()
  })

  it('retries failures a bounded number of times before waiting for the next day', async () => {
    process.env.BASEBALL_LIVE_KR_DB_ENABLED = '1'
    let timer = new Date('2026-06-13T15:00:00.000Z')
    const { timers, setTimer, clearTimer } = createTimers()
    const collect = vi.fn(async () => {
      throw new Error('source unavailable')
    })
    const recordRun = vi.fn()
    const log: AutoCollectionLogger = {
      info: vi.fn(),
      warn: vi.fn(),
      error: vi.fn()
    }
    const scheduler = new AutoCollectionScheduler({
      config: { ...BASE_CONFIG, initialDelayMs: 0 },
      log,
      now: () => timer,
      collect: collect as unknown as typeof import('../src/services/sourceCollectionService.js').collectSourceDates,
      hasRun: () => false,
      recordRun,
      setTimer,
      clearTimer
    })

    scheduler.start()
    for (let attempt = 1; attempt <= MAX_AUTO_COLLECT_FAILED_ATTEMPTS; attempt += 1) {
      timers.at(-1)!.callback()
      await flushAsync()
      expect(recordRun).toHaveBeenCalledTimes(attempt)
      expect(recordRun).toHaveBeenLastCalledWith(expect.objectContaining({
        runKey: autoDailyRunKey('20260613'),
        status: 'failed'
      }))
    }

    expect(collect).toHaveBeenCalledTimes(MAX_AUTO_COLLECT_FAILED_ATTEMPTS)
    expect(timers).toHaveLength(MAX_AUTO_COLLECT_FAILED_ATTEMPTS + 1)
    expect(timers[1].delayMs).toBe(60_000)
    expect(timers[2].delayMs).toBe(60_000)
    expect(timers[3].delayMs).toBe(7_800_000)
    expect(log.warn).toHaveBeenCalledTimes(MAX_AUTO_COLLECT_FAILED_ATTEMPTS - 1)
    expect(log.error).toHaveBeenCalledTimes(MAX_AUTO_COLLECT_FAILED_ATTEMPTS + 1)
    scheduler.stop()
  })

  it('stays idle when disabled', () => {
    const { setTimer, clearTimer } = createTimers()
    const scheduler = new AutoCollectionScheduler({
      config: { ...BASE_CONFIG, enabled: false },
      log: NOOP_LOGGER,
      now: () => new Date('2026-06-13T15:00:00.000Z'),
      setTimer,
      clearTimer
    })

    scheduler.start()
    expect(setTimer).not.toHaveBeenCalled()
  })

  it('persists and reads collection runs and per-day statistics in the database', () => {
    process.env.BASEBALL_LIVE_KR_DB_ENABLED = '1'
    const dir = mkdtempSync(join(tmpdir(), 'baseball-live-kr-collection-runs-'))
    tempDirs.push(dir)
    process.env.BASEBALL_LIVE_KR_DB_PATH = join(dir, 'test.sqlite')

    const runKey = autoDailyRunKey('20260613')
    expect(hasSuccessfulCollectionRun(runKey)).toBe(false)
    recordCollectionRun({
      runKey,
      kind: AUTO_DAILY_KIND,
      targetDate: '20260613',
      status: 'failed',
      startedAt: '2026-06-13T15:00:00.000Z',
      finishedAt: '2026-06-13T15:00:01.000Z',
      summary: { error: 'source unavailable' }
    })
    expect(hasSuccessfulCollectionRun(runKey)).toBe(false)
    expect(listRecentCollectionRuns(1)[0]).toMatchObject({
      runKey,
      status: 'failed',
      summary: { error: 'source unavailable' }
    })

    recordCollectionRun({
      runKey,
      kind: AUTO_DAILY_KIND,
      targetDate: '20260613',
      status: 'succeeded',
      startedAt: '2026-06-13T15:01:00.000Z',
      finishedAt: '2026-06-13T15:01:02.000Z',
      summary: SUMMARY
    })
    expect(hasSuccessfulCollectionRun(runKey)).toBe(true)
    expect(listRecentCollectionRuns(1)[0]).toMatchObject({
      runKey,
      kind: AUTO_DAILY_KIND,
      targetDate: '20260613',
      status: 'succeeded',
      summary: SUMMARY
    })

    expect(hasSuccessfulCollectionDay('20260613')).toBe(false)
    recordCollectionDayStat({
      ...DAILY_SUMMARY,
      status: 'failed',
      collectedAt: DAILY_SUMMARY.finishedAt,
      errorMessage: 'source unavailable'
    })
    expect(hasSuccessfulCollectionDay('20260613')).toBe(false)

    recordCollectionDayStat({
      ...DAILY_SUMMARY,
      status: 'succeeded',
      collectedAt: DAILY_SUMMARY.finishedAt,
      errorMessage: null
    })
    expect(hasSuccessfulCollectionDay('20260613')).toBe(true)
    expect(listRecentCollectionDayStats(5)).toEqual([expect.objectContaining({
      date: '20260613',
      status: 'succeeded',
      durationMs: 1_000,
      requestCount: 3,
      scheduleGames: 1,
      gameListGames: 1,
      games: 1,
      snapshots: 1,
      teamRecords: 2,
      statuses: { final: 1 },
      errorMessage: null
    })])
  })

  it('loads auto collection config defaults and env overrides', () => {
    expect(loadAutoCollectionConfig()).toMatchObject({
      enabled: false,
      hourKst: 2,
      minuteKst: 10,
      requestDelayMs: 1_500,
      windowDays: 7,
      includePlayerRecords: true
    })

    process.env.BASEBALL_LIVE_KR_AUTO_COLLECT_ENABLED = '1'
    process.env.BASEBALL_LIVE_KR_AUTO_COLLECT_HOUR_KST = '3'
    process.env.BASEBALL_LIVE_KR_AUTO_COLLECT_DELAY_MS = '2500'
    process.env.BASEBALL_LIVE_KR_AUTO_COLLECT_WINDOW_DAYS = '3'
    expect(loadAutoCollectionConfig()).toMatchObject({
      enabled: true,
      hourKst: 3,
      requestDelayMs: 2_500,
      windowDays: 3
    })
  })
})
