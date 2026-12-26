import { existsSync, mkdirSync, mkdtempSync, readdirSync, rmSync, utimesSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join } from 'node:path'
import { afterEach, beforeEach, describe, expect, it } from 'vitest'

import { openDatabase } from '../src/db/database.js'
import { prepareDatabaseFile } from '../src/db/databaseFile.js'
import { countRawSources, saveRawSource } from '../src/repositories/rawSourceRepository.js'
import { listTeamSeasonRecords, upsertTeamSeasonRecords } from '../src/repositories/teamRecordRepository.js'

describe('database file', () => {
  let root = ''
  let path = ''

  beforeEach(() => {
    root = mkdtempSync(join(tmpdir(), 'baseball-live-kr-install-'))
    path = join(root, 'data', 'baseball-live-kr.sqlite')
    process.env.BASEBALL_LIVE_KR_DB_ENABLED = '1'
    process.env.BASEBALL_LIVE_KR_DB_PATH = path
  })

  afterEach(() => {
    delete process.env.BASEBALL_LIVE_KR_DB_ENABLED
    delete process.env.BASEBALL_LIVE_KR_DB_PATH
    rmSync(root, { recursive: true, force: true })
  })

  function seed(file: string, wins: number, modifiedAt: number): void {
    mkdirSync(dirname(file), { recursive: true })
    const db = openDatabase(file)
    upsertTeamSeasonRecords('20260613', [{
      teamId: 'LG', teamName: 'LG', rank: 1, wins, losses: 0, draws: 0,
      winRate: null, gamesBack: null, recentTen: null, streak: null
    }], db)
    saveRawSource({ source: 'kbo-official', endpoint: 'x', requestKey: 'x', body: 'page' }, db)
    db.close()
    utimesSync(file, modifiedAt, modifiedAt)
  }

  function storedWins(file: string): (number | null)[] {
    const db = openDatabase(file)
    const wins = listTeamSeasonRecords('20260613', db).map((record) => record.wins)
    db.close()
    return wins
  }

  it('brings over the database of the release that ran last', () => {
    const older = join(root, 'releases', 'v0.1.0', '.data', 'baseball-live-kr.sqlite')
    const newer = join(root, 'releases', 'v0.1.1', '.data', 'baseball-live-kr.sqlite')
    seed(older, 10, 1000)
    seed(newer, 20, 2000)

    expect(prepareDatabaseFile('0.1.2', root)).toEqual({ action: 'adopted', from: newer, to: path })
    expect(storedWins(path)).toEqual([20])
    expect(existsSync(newer)).toBe(true)
    const db = openDatabase(path)
    expect(countRawSources(db)).toBe(0)
    db.close()
  })

  it('backs up once per version, before later writes, and keeps three backups', () => {
    seed(path, 30, 1000)
    const backup = join(root, 'data', 'backups', 'before-0.1.3.sqlite')

    expect(prepareDatabaseFile('0.1.3', root)).toEqual({ action: 'backed-up', from: path, to: backup })
    seed(path, 31, 2000)
    expect(prepareDatabaseFile('0.1.3', root)).toEqual({ action: 'none' })
    expect(storedWins(backup)).toEqual([30])

    for (const [index, version] of ['0.1.4', '0.1.5', '0.1.6'].entries()) {
      prepareDatabaseFile(version, root)
      utimesSync(join(root, 'data', 'backups', `before-${version}.sqlite`), 3000000000 + index, 3000000000 + index)
    }
    expect(readdirSync(join(root, 'data', 'backups')).sort()).toEqual([
      'before-0.1.4.sqlite', 'before-0.1.5.sqlite', 'before-0.1.6.sqlite'
    ])
  })

  it('does nothing on a first install or outside a server install', () => {
    expect(prepareDatabaseFile('0.1.2', root)).toEqual({ action: 'none' })
    expect(prepareDatabaseFile('0.1.2', undefined)).toEqual({ action: 'none' })
    expect(existsSync(path)).toBe(false)
  })
})
