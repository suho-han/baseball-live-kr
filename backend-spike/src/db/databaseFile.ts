import { existsSync, mkdirSync, readdirSync, renameSync, rmSync, statSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { DatabaseSync } from 'node:sqlite'

import { isDatabaseDisabled, resolveDatabasePath } from './database.js'

const BACKUPS_KEPT = 3

/**
 * Copies every table to a new file. Stored KBO responses are left out, because they make up most
 * of the size and can be fetched again.
 */
function copyDatabase(from: string, to: string): void {
  const partial = `${to}.partial`
  mkdirSync(dirname(to), { recursive: true })
  rmSync(partial, { force: true })
  const db = new DatabaseSync(partial)
  try {
    db.exec('pragma foreign_keys = off')
    db.prepare('attach database ? as old').run(from)
    const objects = db.prepare(`
      select type, name, sql from old.sqlite_master
      where sql is not null and name not like 'sqlite_%'
      order by type = 'table' desc
    `).all() as { type: string, name: string, sql: string }[]
    db.exec('begin')
    for (const object of objects) {
      db.exec(object.sql)
      if (object.type === 'table' && object.name !== 'raw_sources') {
        db.exec(`insert into main."${object.name}" select * from old."${object.name}"`)
      }
    }
    db.exec('commit')
  } finally {
    db.close()
  }
  renameSync(partial, to)
}

/** Earlier versions kept the database inside each release folder. Returns the one used last. */
function findPreviousDatabase(installRoot: string): string | null {
  const releasesDir = join(installRoot, 'releases')
  const releases = existsSync(releasesDir) ? readdirSync(releasesDir).map((name) => join(releasesDir, name)) : []
  return [installRoot, ...releases]
    .map((dir) => join(dir, '.data', 'baseball-live-kr.sqlite'))
    .filter((path) => existsSync(path))
    .sort((lhs, rhs) => statSync(rhs).mtimeMs - statSync(lhs).mtimeMs)
    .at(0) ?? null
}

function backupDatabase(path: string, version: string): string | null {
  const backupsDir = join(dirname(path), 'backups')
  const backupPath = join(backupsDir, `before-${version}.sqlite`)
  if (existsSync(backupPath)) {
    return null
  }

  copyDatabase(path, backupPath)
  readdirSync(backupsDir)
    .filter((name) => name.endsWith('.sqlite'))
    .map((name) => join(backupsDir, name))
    .sort((lhs, rhs) => statSync(rhs).mtimeMs - statSync(lhs).mtimeMs)
    .slice(BACKUPS_KEPT)
    .forEach((oldBackup) => rmSync(oldBackup))
  return backupPath
}

export type DatabaseFilePreparation =
  | { readonly action: 'none' }
  | { readonly action: 'adopted' | 'backed-up', readonly from: string, readonly to: string }

/** Runs before the first query: brings over the earlier database once, then backs up before each new version. */
export function prepareDatabaseFile(
  version: string,
  installRoot = process.env.BASEBALL_LIVE_KR_INSTALL_ROOT?.trim()
): DatabaseFilePreparation {
  const path = resolveDatabasePath()
  if (isDatabaseDisabled() || path === ':memory:') {
    return { action: 'none' }
  }

  if (existsSync(path)) {
    const backupPath = backupDatabase(path, version)
    return backupPath ? { action: 'backed-up', from: path, to: backupPath } : { action: 'none' }
  }

  const previous = installRoot ? findPreviousDatabase(installRoot) : null
  if (!previous) {
    return { action: 'none' }
  }

  copyDatabase(previous, path)
  return { action: 'adopted', from: previous, to: path }
}
