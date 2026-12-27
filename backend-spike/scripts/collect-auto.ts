import { loadAutoCollectionConfig } from '../src/config/autoCollectionConfig.js'
import { recordCollectionRun } from '../src/repositories/collectionRunRepository.js'
import {
  collectSourceDates,
  type CollectionProgressEvent
} from '../src/services/sourceCollectionService.js'
import { kboDateWindow, shiftKboDate, toKboDate } from '../src/utils/date.js'

function readArg(name: string): string | undefined {
  const args = process.argv.slice(2)
  const exact = `--${name}`
  for (let index = 0; index < args.length; index += 1) {
    if (args[index] === exact) {
      const value = args[index + 1]
      if (value === undefined || value.startsWith('--')) {
        throw new Error(`--${name} requires a value`)
      }
      return value
    }
  }
  return undefined
}

function hasFlag(name: string): boolean {
  return process.argv.slice(2).includes(`--${name}`)
}

function parseDays(raw: string | undefined, fallback: number): number {
  if (raw === undefined) {
    return fallback
  }
  if (!/^\d+$/.test(raw)) {
    throw new Error(`Invalid --days: ${raw}`)
  }
  const value = Number(raw)
  if (!Number.isSafeInteger(value) || value < 1 || value > 31) {
    throw new Error('--days must be an integer between 1 and 31')
  }
  return value
}

function parseDates(now: Date, defaultDays: number): string[] {
  const datesArg = readArg('dates')
  const dateArg = readArg('date')
  const fromArg = readArg('from')
  const toArg = readArg('to')
  const days = parseDays(readArg('days'), defaultDays)

  if (datesArg !== undefined) {
    const dates = [...new Set(
      datesArg.split(',').map((value) => value.trim()).filter(Boolean).map((value) => toKboDate(value))
    )]
    if (dates.length === 0) {
      throw new Error('--dates must include at least one date')
    }
    return dates
  }

  if (fromArg !== undefined) {
    if (toArg === undefined) {
      throw new Error('--from and --to must be used together')
    }
    const from = toKboDate(fromArg)
    const to = toKboDate(toArg)
    if (from > to) {
      throw new Error('--from must not be after --to')
    }
    const dates: string[] = []
    for (let date = from; date <= to; date = shiftKboDate(date, 1)) {
      dates.push(date)
    }
    return dates
  }

  if (toArg !== undefined) {
    return kboDateWindow(toKboDate(toArg), days)
  }

  if (dateArg !== undefined) {
    return [toKboDate(dateArg)]
  }

  return kboDateWindow(shiftKboDate(toKboDate(undefined, now), -1), days)
}

function parseDelayMs(fallback: number): number {
  const raw = readArg('delay-ms')
  if (raw === undefined) {
    return fallback
  }
  if (!/^\d+$/.test(raw)) {
    throw new Error(`Invalid --delay-ms: ${raw}`)
  }
  const value = Number(raw)
  if (!Number.isSafeInteger(value)) {
    throw new Error(`Invalid --delay-ms: ${raw}`)
  }
  return value
}

function logProgress(event: CollectionProgressEvent): void {
  if (event.type === 'date') {
    const summary = event.summary
    console.error(
      `[collect:auto] stored ${summary.date}: games=${summary.games} snapshots=${summary.snapshots} `
      + `teamRecords=${summary.teamRecords} requests=${summary.requestCount} durationMs=${summary.durationMs}`
    )
  } else if (event.type === 'dateFailed') {
    console.error(`[collect:auto] failed ${event.failure.date}: ${event.failure.error}`)
  } else if (event.type === 'dateSkipped') {
    console.error(`[collect:auto] skipped ${event.date} (already succeeded)`)
  } else if (event.type === 'playerRecords') {
    const summary = event.summary
    console.error(
      `[collect:auto] stored player records (${summary.date}): batting=${summary.batting} pitching=${summary.pitching}`
    )
  } else if (event.type === 'playerRecordsFailed') {
    console.error(`[collect:auto] failed player records: ${event.error}`)
  }
}

const now = new Date()
const config = loadAutoCollectionConfig()
const dates = parseDates(now, config.windowDays)
const includePlayerRecords = hasFlag('no-player-records')
  ? false
  : hasFlag('include-player-records') ? true : config.includePlayerRecords
const skipCollected = !hasFlag('force')
const playerRecordDate = readArg('player-date') ?? dates.at(-1)
const summary = await collectSourceDates(dates, {
  delayMs: parseDelayMs(config.requestDelayMs),
  includePlayerRecords,
  skipCollected,
  ...(playerRecordDate === undefined ? {} : { playerRecordDate }),
  now: () => new Date(),
  onProgress: logProgress
})

const failed = summary.failures.length > 0 || summary.playerRecordsError !== null
const failureMessages: string[] = []
if (summary.failures.length > 0) {
  failureMessages.push(`failed dates: ${summary.failures.map((failure) => failure.date).join(', ')}`)
}
if (summary.playerRecordsError !== null) {
  failureMessages.push(`player records: ${summary.playerRecordsError}`)
}
const error = failureMessages.length > 0 ? failureMessages.join('; ') : null
const fromDate = dates[0] ?? summary.requestedDates[0] ?? toKboDate(undefined, now)
const toDate = dates.at(-1) ?? summary.requestedDates.at(-1) ?? fromDate
console.error(
  `[collect:auto] summary: requested=${summary.totals.requestedDates} `
  + `collected=${summary.totals.collectedDates} skipped=${summary.totals.skippedDates} `
  + `failed=${summary.totals.failedDates} games=${summary.totals.games} `
  + `snapshots=${summary.totals.snapshots} teamRecords=${summary.totals.teamRecords} `
  + `requests=${summary.requestCount} durationMs=${summary.durationMs}`
)
try {
  recordCollectionRun({
    runKey: `manual-cli:${summary.finishedAt}`,
    kind: 'manual-cli',
    targetDate: toDate,
    status: failed ? 'failed' : 'succeeded',
    startedAt: summary.startedAt,
    finishedAt: summary.finishedAt,
    summary: {
      ...summary,
      fromDate,
      toDate,
      windowDays: dates.length,
      error
    }
  })
} catch (recordError) {
  console.error(`[collect:auto] failed to record collection run: ${recordError instanceof Error ? recordError.message : String(recordError)}`)
}

console.log(JSON.stringify({
  command: 'collect:auto',
  dates,
  skipCollected,
  includePlayerRecords,
  summary
}, null, 2))

if (failed) {
  process.exitCode = 1
}
