import { prepareDatabaseFile } from './db/databaseFile.js'
import { buildServer } from './server.js'
import { startAutoSourceCollection, type AutoCollectionScheduler } from './services/autoCollectionScheduler.js'
import { backendVersion } from './version.js'

const port = Number(process.env.PORT ?? 17361)
const host = process.env.HOST ?? '127.0.0.1'

const server = buildServer()

try {
  const preparation = prepareDatabaseFile(backendVersion)
  if (preparation.action !== 'none') {
    server.log.info({ database: preparation }, 'database file prepared')
  }
} catch (error) {
  // The scores do not need the database. Leaving it off keeps an empty file from replacing the
  // earlier records, so the next start can try again.
  process.env.BASEBALL_LIVE_KR_DB_DISABLED = '1'
  server.log.error({ err: error }, 'failed to prepare the database file')
}

let autoCollection: AutoCollectionScheduler | null = null
server.addHook('onClose', async () => {
  autoCollection?.stop()
})

try {
  await server.listen({ port, host })
  server.log.info({ port, host, version: backendVersion }, 'backend-spike server started')
  autoCollection = startAutoSourceCollection(server.log)
} catch (error) {
  const startError = error instanceof Error ? error : new Error(String(error))
  server.log.error(startError, 'failed to start backend-spike server')
  process.exit(1)
}
