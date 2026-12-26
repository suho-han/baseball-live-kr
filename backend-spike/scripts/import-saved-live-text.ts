import { existsSync, readdirSync, readFileSync, statSync } from 'node:fs'
import { join } from 'node:path'
import { parseArgs } from 'node:util'

import { openDatabase, resolveDatabasePath } from '../src/db/database.js'
import { savePlateAppearances } from '../src/repositories/plateAppearanceRepository.js'
import { decodeSavedPage, readSavedLiveTextPage, SAVED_PAGE_SOURCE, SavedPageError } from '../src/services/savedLiveTextPage.js'

const USAGE = `사용법: npm run import:live-text -- <저장한 .html 파일 또는 폴더>... [--write] [--game <경기 ID>]
  --write  DB에 저장해요. 없으면 읽은 결과만 보여 줘요.
  --game   파일에서 경기를 알 수 없을 때 직접 적어요. 파일 하나에만 쓸 수 있어요.`

function htmlFiles(path: string): string[] {
  if (!existsSync(path)) {
    throw new SavedPageError(`파일이 없어요: ${path}`)
  }
  return statSync(path).isDirectory()
    ? readdirSync(path).filter((name) => /\.html?$/i.test(name)).sort().map((name) => join(path, name))
    : [path]
}

function main(): void {
  const { values, positionals } = parseArgs({
    allowPositionals: true,
    options: { write: { type: 'boolean', default: false }, game: { type: 'string' } }
  })
  const files = positionals.flatMap(htmlFiles)
  if (files.length === 0 || (values.game !== undefined && files.length > 1)) {
    throw new SavedPageError(USAGE)
  }

  const db = values.write ? openDatabase() : null
  let failed = 0
  try {
    for (const file of files) {
      try {
        const { game, page } = readSavedLiveTextPage(decodeSavedPage(readFileSync(file)), file, values.game)
        const unread = page.appearances.filter((item) => item.outcome === 'unknown')
        const unpitched = page.appearances.filter((item) => item.pitcher === null)
        const last = page.halves.at(-1)
        console.log(`${game.gameId}: ${last?.inning}회${last?.half === 'top' ? '초' : '말'}까지 ${page.appearances.length}타석`)
        for (const item of unread) {
          console.log(`  결과를 읽지 못함: ${item.inning}회 ${item.batter} : ${item.text}`)
        }
        if (unpitched.length > 0) {
          console.log(`  투수를 알 수 없어 전적에서 빠짐: ${unpitched.length}타석`)
        }
        if (db) {
          savePlateAppearances(game, page, SAVED_PAGE_SOURCE, db)
        }
      } catch (error) {
        if (!(error instanceof SavedPageError)) {
          throw error
        }
        failed += 1
        console.error(`${file}: ${error.message}`)
      }
    }
  } finally {
    db?.close()
  }

  const read = files.length - failed
  console.log(db ? `${read}경기를 저장했어요: ${resolveDatabasePath()}` : `${read}경기를 읽었어요. 저장하려면 --write를 붙이세요.`)
  if (failed > 0) {
    process.exitCode = 1
  }
}

try {
  main()
} catch (error) {
  if (!(error instanceof SavedPageError)) {
    throw error
  }
  console.error(error.message)
  process.exitCode = 1
}
