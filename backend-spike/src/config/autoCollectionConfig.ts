const DEFAULT_AUTO_COLLECT_HOUR_KST = 2
const DEFAULT_AUTO_COLLECT_MINUTE_KST = 10
const DEFAULT_AUTO_COLLECT_DELAY_MS = 1_500
const DEFAULT_AUTO_COLLECT_RETRY_MS = 15 * 60_000
const DEFAULT_AUTO_COLLECT_INITIAL_DELAY_MS = 2_000
const DEFAULT_AUTO_COLLECT_WINDOW_DAYS = 7
const DEFAULT_AUTO_COLLECT_MAX_WINDOW_DAYS = 31

export interface AutoCollectionConfig {
  readonly enabled: boolean
  readonly hourKst: number
  readonly minuteKst: number
  readonly requestDelayMs: number
  readonly retryDelayMs: number
  readonly initialDelayMs: number
  readonly windowDays: number
  readonly includePlayerRecords: boolean
}

function integerEnv(name: string, fallback: number, min: number, max: number): number {
  const raw = process.env[name]?.trim()
  if (raw === undefined || !/^\d+$/.test(raw)) {
    return fallback
  }

  const value = Number(raw)
  return Number.isSafeInteger(value) && value >= min && value <= max ? value : fallback
}

function booleanEnv(name: string, fallback: boolean): boolean {
  const raw = process.env[name]?.trim()
  if (raw === '1') {
    return true
  }
  if (raw === '0') {
    return false
  }
  return fallback
}

function enabledByDefault(): boolean {
  return process.env.NODE_ENV === 'production'
}

export function loadAutoCollectionConfig(): AutoCollectionConfig {
  return {
    enabled: booleanEnv('BASEBALL_LIVE_KR_AUTO_COLLECT_ENABLED', enabledByDefault()),
    hourKst: integerEnv('BASEBALL_LIVE_KR_AUTO_COLLECT_HOUR_KST', DEFAULT_AUTO_COLLECT_HOUR_KST, 0, 23),
    minuteKst: integerEnv('BASEBALL_LIVE_KR_AUTO_COLLECT_MINUTE_KST', DEFAULT_AUTO_COLLECT_MINUTE_KST, 0, 59),
    requestDelayMs: integerEnv('BASEBALL_LIVE_KR_AUTO_COLLECT_DELAY_MS', DEFAULT_AUTO_COLLECT_DELAY_MS, 0, 60_000),
    retryDelayMs: integerEnv('BASEBALL_LIVE_KR_AUTO_COLLECT_RETRY_MS', DEFAULT_AUTO_COLLECT_RETRY_MS, 1_000, 86_400_000),
    initialDelayMs: integerEnv('BASEBALL_LIVE_KR_AUTO_COLLECT_INITIAL_DELAY_MS', DEFAULT_AUTO_COLLECT_INITIAL_DELAY_MS, 0, 86_400_000),
    windowDays: integerEnv('BASEBALL_LIVE_KR_AUTO_COLLECT_WINDOW_DAYS', DEFAULT_AUTO_COLLECT_WINDOW_DAYS, 1, DEFAULT_AUTO_COLLECT_MAX_WINDOW_DAYS),
    includePlayerRecords: booleanEnv('BASEBALL_LIVE_KR_AUTO_COLLECT_PLAYER_RECORDS', true)
  }
}
