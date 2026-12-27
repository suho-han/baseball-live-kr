import type { DatabaseSync } from 'node:sqlite'

import { getDatabase, isDatabaseDisabled } from '../db/database.js'

export type CollectionDayStatus = 'succeeded' | 'failed'

export interface CollectionDayStatInput {
  readonly date: string
  readonly status: CollectionDayStatus
  readonly collectedAt: string
  readonly durationMs: number
  readonly requestCount: number
  readonly scheduleGames: number
  readonly gameListGames: number
  readonly games: number
  readonly snapshots: number
  readonly teamRecords: number
  readonly statuses: Readonly<Record<string, number>>
  readonly errorMessage?: string | null
}

export interface CollectionDayStat {
  readonly date: string
  readonly status: CollectionDayStatus
  readonly collectedAt: string
  readonly durationMs: number
  readonly requestCount: number
  readonly scheduleGames: number
  readonly gameListGames: number
  readonly games: number
  readonly snapshots: number
  readonly teamRecords: number
  readonly statuses: Record<string, number>
  readonly errorMessage: string | null
}

function parseStatuses(value: string): Record<string, number> {
  try {
    const parsed: unknown = JSON.parse(value)
    if (parsed === null || typeof parsed !== 'object' || Array.isArray(parsed)) {
      return {}
    }
    return Object.fromEntries(
      Object.entries(parsed).filter((entry): entry is [string, number] => typeof entry[1] === 'number')
    )
  } catch {
    return {}
  }
}

export function recordCollectionDayStat(input: CollectionDayStatInput, db?: DatabaseSync): void {
  if (db == null && isDatabaseDisabled()) {
    return
  }

  const database = db ?? getDatabase()
  database.prepare(`
    insert into collection_day_stats (
      date,
      status,
      collected_at,
      duration_ms,
      request_count,
      schedule_games,
      game_list_games,
      games,
      snapshots,
      team_records,
      statuses_json,
      error_message
    )
    values (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    on conflict(date) do update set
      status = excluded.status,
      collected_at = excluded.collected_at,
      duration_ms = excluded.duration_ms,
      request_count = excluded.request_count,
      schedule_games = excluded.schedule_games,
      game_list_games = excluded.game_list_games,
      games = excluded.games,
      snapshots = excluded.snapshots,
      team_records = excluded.team_records,
      statuses_json = excluded.statuses_json,
      error_message = excluded.error_message
  `).run(
    input.date,
    input.status,
    input.collectedAt,
    input.durationMs,
    input.requestCount,
    input.scheduleGames,
    input.gameListGames,
    input.games,
    input.snapshots,
    input.teamRecords,
    JSON.stringify(input.statuses),
    input.errorMessage ?? null
  )
}

export function hasSuccessfulCollectionDay(date: string, db?: DatabaseSync): boolean {
  if (db == null && isDatabaseDisabled()) {
    return false
  }

  const database = db ?? getDatabase()
  const row = database.prepare(`
    select 1 as found
    from collection_day_stats
    where date = ? and status = 'succeeded'
    limit 1
  `).get(date)
  return row !== undefined
}

export function listRecentCollectionDayStats(limit = 30, db?: DatabaseSync): CollectionDayStat[] {
  if (db == null && isDatabaseDisabled()) {
    return []
  }

  const database = db ?? getDatabase()
  const rows = database.prepare(`
    select
      date,
      status,
      collected_at,
      duration_ms,
      request_count,
      schedule_games,
      game_list_games,
      games,
      snapshots,
      team_records,
      statuses_json,
      error_message
    from collection_day_stats
    order by collected_at desc, date desc
    limit ?
  `).all(Math.max(1, Math.trunc(limit))) as {
    date: string
    status: string
    collected_at: string
    duration_ms: number
    request_count: number
    schedule_games: number
    game_list_games: number
    games: number
    snapshots: number
    team_records: number
    statuses_json: string
    error_message: string | null
  }[]

  return rows.map((row) => ({
    date: row.date,
    status: row.status === 'succeeded' ? 'succeeded' : 'failed',
    collectedAt: row.collected_at,
    durationMs: row.duration_ms,
    requestCount: row.request_count,
    scheduleGames: row.schedule_games,
    gameListGames: row.game_list_games,
    games: row.games,
    snapshots: row.snapshots,
    teamRecords: row.team_records,
    statuses: parseStatuses(row.statuses_json),
    errorMessage: row.error_message
  }))
}
