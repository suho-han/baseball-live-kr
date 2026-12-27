import type { DatabaseSync } from 'node:sqlite'

import { getDatabase, isDatabaseDisabled } from '../db/database.js'

export type CollectionRunStatus = 'succeeded' | 'failed'

export interface CollectionRunInput {
  readonly runKey: string
  readonly kind: string
  readonly targetDate: string
  readonly status: CollectionRunStatus
  readonly startedAt: string
  readonly finishedAt: string
  readonly summary?: unknown
}

export function recordCollectionRun(input: CollectionRunInput, db?: DatabaseSync): void {
  if (isDatabaseDisabled()) {
    return
  }

  const database = db ?? getDatabase()
  database.prepare(`
    insert into collection_runs (
      run_key,
      kind,
      target_date,
      status,
      started_at,
      finished_at,
      summary_json
    )
    values (?, ?, ?, ?, ?, ?, ?)
    on conflict(run_key) do update set
      kind = excluded.kind,
      target_date = excluded.target_date,
      status = excluded.status,
      started_at = excluded.started_at,
      finished_at = excluded.finished_at,
      summary_json = excluded.summary_json
  `).run(
    input.runKey,
    input.kind,
    input.targetDate,
    input.status,
    input.startedAt,
    input.finishedAt,
    input.summary === undefined ? null : JSON.stringify(input.summary)
  )
}

export function hasSuccessfulCollectionRun(runKey: string, db?: DatabaseSync): boolean {
  if (db == null && isDatabaseDisabled()) {
    return false
  }

  const database = db ?? getDatabase()
  const row = database.prepare(`
    select 1 as found
    from collection_runs
    where run_key = ? and status = 'succeeded'
    limit 1
  `).get(runKey)
  return row !== undefined
}

export interface CollectionRunRecord {
  readonly runKey: string
  readonly kind: string
  readonly targetDate: string
  readonly status: string
  readonly startedAt: string
  readonly finishedAt: string
  readonly summary: unknown
}

export function listRecentCollectionRuns(limit = 20, db?: DatabaseSync): CollectionRunRecord[] {
  if (db == null && isDatabaseDisabled()) {
    return []
  }

  const database = db ?? getDatabase()
  const rows = database.prepare(`
    select run_key, kind, target_date, status, started_at, finished_at, summary_json
    from collection_runs
    order by finished_at desc, run_key desc
    limit ?
  `).all(Math.max(1, Math.trunc(limit))) as {
    run_key: string
    kind: string
    target_date: string
    status: string
    started_at: string
    finished_at: string
    summary_json: string | null
  }[]

  return rows.map((row) => {
    let summary: unknown = null
    if (row.summary_json !== null) {
      try {
        summary = JSON.parse(row.summary_json)
      } catch {
        summary = row.summary_json
      }
    }
    return {
      runKey: row.run_key,
      kind: row.kind,
      targetDate: row.target_date,
      status: row.status,
      startedAt: row.started_at,
      finishedAt: row.finished_at,
      summary
    }
  })
}
