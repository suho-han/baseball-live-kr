import { loadAutoCollectionConfig, type AutoCollectionConfig } from '../config/autoCollectionConfig.js'
import { isDatabaseDisabled } from '../db/database.js'
import {
  hasSuccessfulCollectionRun,
  recordCollectionRun,
  type CollectionRunInput
} from '../repositories/collectionRunRepository.js'
import { kboDateWindow, shiftKboDate, toKboDate } from '../utils/date.js'
import { collectSourceDates, type SourceCollectionRunSummary } from './sourceCollectionService.js'

export const AUTO_DAILY_KIND = 'auto-daily'
export const MAX_AUTO_COLLECT_FAILED_ATTEMPTS = 3

const KST_OFFSET_MS = 9 * 60 * 60 * 1000
const ONE_DAY_MS = 86_400_000

export interface AutoCollectionLogger {
  info: (details: Record<string, unknown>, message?: string) => void
  warn: (details: Record<string, unknown>, message?: string) => void
  error: (details: Record<string, unknown>, message?: string) => void
}

export interface AutoCollectionRunSummary extends SourceCollectionRunSummary {
  readonly fromDate: string
  readonly toDate: string
  readonly windowDays: number
  readonly error: string | null
}

export type AutoCollectionRunResult =
  | {
      readonly status: 'skipped'
      readonly reason: 'already-completed'
      readonly targetDate: string
      readonly fromDate: string
      readonly toDate: string
      readonly runKey: string
    }
  | {
      readonly status: 'succeeded'
      readonly targetDate: string
      readonly fromDate: string
      readonly toDate: string
      readonly runKey: string
      readonly summary: AutoCollectionRunSummary
    }
  | {
      readonly status: 'failed'
      readonly targetDate: string
      readonly fromDate: string
      readonly toDate: string
      readonly runKey: string
      readonly summary: AutoCollectionRunSummary | null
      readonly error: string
    }

export interface AutoCollectionSchedulerOptions {
  readonly config?: AutoCollectionConfig
  readonly log?: AutoCollectionLogger
  readonly now?: () => Date
  readonly collect?: typeof collectSourceDates
  readonly hasRun?: (runKey: string) => boolean
  readonly recordRun?: (input: CollectionRunInput) => void
  readonly setTimer?: (callback: () => void, delayMs: number) => ReturnType<typeof setTimeout>
  readonly clearTimer?: (timer: ReturnType<typeof setTimeout>) => void
}

const NOOP_LOGGER: AutoCollectionLogger = {
  info: () => {},
  warn: () => {},
  error: () => {}
}

export function autoDailyRunKey(targetDate: string): string {
  return `${AUTO_DAILY_KIND}:${targetDate}`
}

export function previousKboDateAt(now: Date): string {
  return shiftKboDate(toKboDate(undefined, now), -1)
}

/** The collection window ending on the previous KST day, inclusive. */
export function previousKboDateWindowAt(now: Date, days: number): string[] {
  return kboDateWindow(previousKboDateAt(now), days)
}

/** The next occurrence of the configured KST clock time, strictly after `now`. */
export function nextKstRunAt(now: Date, hourKst: number, minuteKst: number): Date {
  const kstWallClock = new Date(now.getTime() + KST_OFFSET_MS)
  let target = Date.UTC(
    kstWallClock.getUTCFullYear(),
    kstWallClock.getUTCMonth(),
    kstWallClock.getUTCDate(),
    hourKst,
    minuteKst
  ) - KST_OFFSET_MS

  if (target <= now.getTime()) {
    target += ONE_DAY_MS
  }

  return new Date(target)
}

function errorMessage(error: unknown): string {
  return error instanceof Error ? error.message : String(error)
}

export class AutoCollectionScheduler {
  private readonly config: AutoCollectionConfig
  private readonly log: AutoCollectionLogger
  private readonly now: () => Date
  private readonly collect: typeof collectSourceDates
  private readonly hasRun: (runKey: string) => boolean
  private readonly recordRun: (input: CollectionRunInput) => void
  private readonly setTimer: (callback: () => void, delayMs: number) => ReturnType<typeof setTimeout>
  private readonly clearTimer: (timer: ReturnType<typeof setTimeout>) => void
  private timer: ReturnType<typeof setTimeout> | null = null
  private stopped = true
  private running = false
  private failedAttempts = 0
  private failedTargetDate: string | null = null

  constructor(options: AutoCollectionSchedulerOptions = {}) {
    this.config = options.config ?? loadAutoCollectionConfig()
    this.log = options.log ?? NOOP_LOGGER
    this.now = options.now ?? (() => new Date())
    this.collect = options.collect ?? collectSourceDates
    this.hasRun = options.hasRun ?? ((runKey) => hasSuccessfulCollectionRun(runKey))
    this.recordRun = options.recordRun ?? ((input) => recordCollectionRun(input))
    this.setTimer = options.setTimer ?? ((callback, delayMs) => setTimeout(callback, delayMs))
    this.clearTimer = options.clearTimer ?? ((timer) => clearTimeout(timer))
  }

  start(): void {
    if (!this.stopped) {
      return
    }

    if (!this.config.enabled) {
      this.log.info({}, 'auto source collection disabled')
      return
    }

    if (isDatabaseDisabled()) {
      this.log.warn({}, 'auto source collection skipped because the database is disabled')
      return
    }

    this.stopped = false
    this.log.info({
      hourKst: this.config.hourKst,
      minuteKst: this.config.minuteKst,
      requestDelayMs: this.config.requestDelayMs,
      windowDays: this.config.windowDays,
      includePlayerRecords: this.config.includePlayerRecords,
      initialDelayMs: this.config.initialDelayMs
    }, 'auto source collection scheduled')
    this.arm(this.config.initialDelayMs)
  }

  stop(): void {
    this.stopped = true
    if (this.timer !== null) {
      this.clearTimer(this.timer)
      this.timer = null
    }
  }

  async runOnce(): Promise<AutoCollectionRunResult> {
    const currentDate = this.now()
    const targetDate = previousKboDateAt(currentDate)
    const windowDates = previousKboDateWindowAt(currentDate, this.config.windowDays)
    const fromDate = windowDates[0] ?? targetDate
    const toDate = windowDates.at(-1) ?? targetDate
    const runKey = autoDailyRunKey(targetDate)

    if (this.hasRun(runKey)) {
      this.log.info({
        targetDate,
        fromDate,
        toDate,
        windowDays: this.config.windowDays,
        runKey
      }, 'auto source collection skipped because it already completed')
      return {
        status: 'skipped',
        reason: 'already-completed',
        targetDate,
        fromDate,
        toDate,
        runKey
      }
    }

    const startedAt = currentDate.toISOString()
    this.log.info({
      runKey,
      fromDate,
      toDate,
      windowDays: this.config.windowDays,
      includePlayerRecords: this.config.includePlayerRecords,
      requestDelayMs: this.config.requestDelayMs
    }, 'auto source collection started')

    let collection: SourceCollectionRunSummary
    try {
      let completedDates = 0
      let failedDates = 0
      collection = await this.collect(windowDates, {
        delayMs: this.config.requestDelayMs,
        includePlayerRecords: this.config.includePlayerRecords,
        playerRecordDate: toDate,
        skipCollected: true,
        now: this.now,
        onPlan: (plan) => {
          this.log.info({
            runKey,
            requestedDates: plan.requestedDates,
            pendingDates: plan.pendingDates,
            skippedDates: plan.skippedDates
          }, 'auto source collection plan')
        },
        onProgress: (event) => {
          if (event.type === 'date') {
            completedDates += 1
            this.log.info({
              runKey,
              date: event.summary.date,
              games: event.summary.games,
              snapshots: event.summary.snapshots,
              teamRecords: event.summary.teamRecords,
              statuses: event.summary.statuses,
              durationMs: event.summary.durationMs,
              requestCount: event.summary.requestCount,
              completedDates,
              failedDates
            }, 'auto source collection stored date')
          } else if (event.type === 'dateFailed') {
            failedDates += 1
            this.log.error({
              runKey,
              date: event.failure.date,
              error: event.failure.error,
              durationMs: event.failure.durationMs,
              requestCount: event.failure.requestCount,
              completedDates,
              failedDates
            }, 'auto source collection failed date')
          } else if (event.type === 'playerRecords') {
            this.log.info({
              runKey,
              date: event.summary.date,
              batting: event.summary.batting,
              pitching: event.summary.pitching,
              koreanNameCandidates: event.summary.koreanNameCandidates,
              koreanDetailStats: event.summary.koreanDetailStats
            }, 'auto source collection stored player records')
          } else if (event.type === 'playerRecordsFailed') {
            this.log.error({
              runKey,
              error: event.error
            }, 'auto source collection failed player records')
          }
        }
      })
    } catch (error) {
      const finishedAt = this.now().toISOString()
      const message = errorMessage(error)
      try {
        this.recordRun({
          runKey,
          kind: AUTO_DAILY_KIND,
          targetDate,
          status: 'failed',
          startedAt,
          finishedAt,
          summary: {
            fromDate,
            toDate,
            windowDays: this.config.windowDays,
            error: message
          }
        })
      } catch (recordError) {
        this.log.error({ err: recordError, runKey }, 'failed to record auto source collection failure')
      }
      this.log.error({
        runKey,
        fromDate,
        toDate,
        windowDays: this.config.windowDays,
        err: error
      }, 'auto source collection failed')
      return {
        status: 'failed',
        targetDate,
        fromDate,
        toDate,
        runKey,
        summary: null,
        error: message
      }
    }

    const finishedAt = this.now().toISOString()
    const failureMessages: string[] = []
    if (collection.failures.length > 0) {
      failureMessages.push(`failed dates: ${collection.failures.map((failure) => failure.date).join(', ')}`)
    }
    if (collection.playerRecordsError !== null) {
      failureMessages.push(`player records: ${collection.playerRecordsError}`)
    }
    const collectionError = failureMessages.length > 0 ? failureMessages.join('; ') : null
    const summary: AutoCollectionRunSummary = {
      ...collection,
      fromDate,
      toDate,
      windowDays: this.config.windowDays,
      error: collectionError
    }
    const status = collectionError === null ? 'succeeded' : 'failed'
    this.recordRun({
      runKey,
      kind: AUTO_DAILY_KIND,
      targetDate,
      status,
      startedAt,
      finishedAt,
      summary
    })

    if (collectionError === null) {
      this.log.info({
        runKey,
        fromDate,
        toDate,
        windowDays: summary.windowDays,
        requestedDates: summary.totals.requestedDates,
        collectedDates: summary.totals.collectedDates,
        skippedDates: summary.totals.skippedDates,
        failedDates: summary.totals.failedDates,
        games: summary.totals.games,
        snapshots: summary.totals.snapshots,
        teamRecords: summary.totals.teamRecords,
        statuses: summary.totals.statuses,
        playerRecords: summary.playerRecords,
        requestCount: summary.requestCount,
        durationMs: summary.durationMs
      }, 'auto source collection completed')
      return {
        status: 'succeeded',
        targetDate,
        fromDate,
        toDate,
        runKey,
        summary
      }
    }

    this.log.error({
      runKey,
      fromDate,
      toDate,
      windowDays: summary.windowDays,
      error: collectionError,
      requestedDates: summary.totals.requestedDates,
      collectedDates: summary.totals.collectedDates,
      skippedDates: summary.totals.skippedDates,
      failedDates: summary.totals.failedDates,
      failures: summary.failures,
      playerRecordsError: summary.playerRecordsError,
      requestCount: summary.requestCount,
      durationMs: summary.durationMs
    }, 'auto source collection completed with failures')
    return {
      status: 'failed',
      targetDate,
      fromDate,
      toDate,
      runKey,
      summary,
      error: collectionError
    }
  }

  private arm(delayMs: number): void {
    if (this.stopped || this.timer !== null) {
      return
    }

    this.timer = this.setTimer(() => {
      this.timer = null
      void this.runScheduled()
    }, Math.max(0, delayMs))
    this.timer.unref?.()
  }

  private async runScheduled(): Promise<void> {
    if (this.stopped || this.running) {
      return
    }

    this.running = true
    let failed = false
    let failedRunKey: string | null = null
    let failureMessage: string | null = null
    const targetDate = previousKboDateAt(this.now())
    if (this.failedTargetDate !== targetDate) {
      this.failedAttempts = 0
    }

    try {
      const result = await this.runOnce()
      if (result.status === 'failed') {
        failed = true
        failedRunKey = result.runKey
        failureMessage = result.error
        this.failedAttempts += 1
        this.failedTargetDate = targetDate
      } else {
        this.failedAttempts = 0
        this.failedTargetDate = null
      }
    } catch (error) {
      failed = true
      failureMessage = errorMessage(error)
      this.failedAttempts += 1
      this.failedTargetDate = targetDate
      this.log.error({
        err: error,
        failedAttempts: this.failedAttempts,
        maxFailedAttempts: MAX_AUTO_COLLECT_FAILED_ATTEMPTS
      }, 'auto source collection failed')
    } finally {
      this.running = false
      if (!this.stopped) {
        if (failed && this.failedAttempts < MAX_AUTO_COLLECT_FAILED_ATTEMPTS) {
          this.log.warn({
            runKey: failedRunKey,
            failedAttempts: this.failedAttempts,
            maxFailedAttempts: MAX_AUTO_COLLECT_FAILED_ATTEMPTS,
            retryDelayMs: this.config.retryDelayMs,
            error: failureMessage
          }, 'auto source collection retry scheduled')
          this.arm(this.config.retryDelayMs)
        } else {
          if (failed) {
            this.log.error({
              runKey: failedRunKey,
              failedAttempts: this.failedAttempts,
              maxFailedAttempts: MAX_AUTO_COLLECT_FAILED_ATTEMPTS,
              error: failureMessage
            }, 'auto source collection retries exhausted for target date')
          }
          this.failedAttempts = 0
          this.failedTargetDate = null
          const now = this.now()
          this.arm(nextKstRunAt(now, this.config.hourKst, this.config.minuteKst).getTime() - now.getTime())
        }
      }
    }
  }
}

export function startAutoSourceCollection(log?: AutoCollectionLogger): AutoCollectionScheduler {
  const scheduler = new AutoCollectionScheduler({ config: loadAutoCollectionConfig(), log })
  scheduler.start()
  return scheduler
}
