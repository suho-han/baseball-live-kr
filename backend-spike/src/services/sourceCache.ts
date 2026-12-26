import { recordSourceFailure } from '../observability/metrics.js'
import { BoundedMap } from '../utils/boundedMap.js'

const RETRY_AFTER_FAILURE_MS = 60_000

interface Entry<T> {
  readonly value: T
  readonly expiresAt: number
}

/** Caches one kind of KBO response by key, and shares a request that is already running. */
export class SourceCache<T> {
  private readonly entries: BoundedMap<string, Entry<T>>
  private readonly retryAt: BoundedMap<string, number>
  private readonly inFlight = new Map<string, Promise<T>>()

  constructor(
    maxEntries: number,
    private readonly ttlMs: (key: string, value: T) => number
  ) {
    this.entries = new BoundedMap(maxEntries)
    this.retryAt = new BoundedMap(maxEntries)
  }

  /** Rejects when there is no fresh value and the source fails. */
  async get(key: string, load: () => Promise<T>): Promise<T> {
    const entry = this.entries.get(key)
    if (entry && entry.expiresAt > Date.now()) {
      return entry.value
    }

    const running = this.inFlight.get(key)
    if (running) {
      return running
    }

    const request = (async () => {
      try {
        const value = await load()
        this.entries.set(key, { value, expiresAt: Date.now() + this.ttlMs(key, value) })
        this.retryAt.delete(key)
        return value
      } finally {
        this.inFlight.delete(key)
      }
    })()
    this.inFlight.set(key, request)
    return request
  }

  /** For data the response can do without: falls back to the last value, or null, and waits before retrying. */
  async getOrStale(key: string, load: () => Promise<T>): Promise<T | null> {
    if ((this.retryAt.get(key) ?? 0) <= Date.now()) {
      try {
        return await this.get(key, load)
      } catch {
        recordSourceFailure()
        this.retryAt.set(key, Date.now() + RETRY_AFTER_FAILURE_MS)
      }
    }

    return this.entries.get(key)?.value ?? null
  }

  clear(): void {
    this.entries.clear()
    this.retryAt.clear()
    this.inFlight.clear()
  }
}
