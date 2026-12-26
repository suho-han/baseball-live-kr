import { recordSourceFailure } from '../observability/metrics.js'
import { BoundedMap } from '../utils/boundedMap.js'

const RETRY_AFTER_FAILURE_MS = 60_000

interface Entry<T> {
  readonly value: T
  readonly expiresAt: number
  readonly staleUntil: number
}

/** Caches one kind of KBO response by key, and shares a request that is already running. */
export class SourceCache<T> {
  private readonly entries: BoundedMap<string, Entry<T>>
  private readonly retryAt: BoundedMap<string, number>
  private readonly inFlight = new Map<string, Promise<T>>()

  constructor(
    maxEntries: number,
    private readonly ttlMs: (key: string, value: T) => number,
    /** How long after expiry `getOrStale` may still return the value. */
    private readonly staleMs: (key: string, value: T) => number = () => Number.POSITIVE_INFINITY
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
        const expiresAt = Date.now() + this.ttlMs(key, value)
        this.entries.set(key, { value, expiresAt, staleUntil: expiresAt + this.staleMs(key, value) })
        this.retryAt.delete(key)
        return value
      } finally {
        this.inFlight.delete(key)
      }
    })()
    this.inFlight.set(key, request)
    return request
  }

  /** For data the response can do without: falls back to the last value while `staleMs` allows, else null, and waits before retrying. */
  async getOrStale(key: string, load: () => Promise<T>): Promise<T | null> {
    if ((this.retryAt.get(key) ?? 0) <= Date.now()) {
      try {
        return await this.get(key, load)
      } catch {
        recordSourceFailure()
        this.retryAt.set(key, Date.now() + RETRY_AFTER_FAILURE_MS)
      }
    }

    const entry = this.entries.get(key)
    return entry && entry.staleUntil > Date.now() ? entry.value : null
  }

  clear(): void {
    this.entries.clear()
    this.retryAt.clear()
    this.inFlight.clear()
  }
}
