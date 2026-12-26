import { KboDateInputError, toKboDate } from './date.js'

const FIRST_SEASON = 2025

export class RequestInputError extends Error {
  constructor(message: string) {
    super(message)
    this.name = 'RequestInputError'
  }
}

/** Checked before every route. The seasons are limited, because each new date can cost requests to KBO. */
export function validateQuery(query: unknown): void {
  const parameters = (query ?? {}) as Record<string, unknown>
  for (const [name, value] of Object.entries(parameters)) {
    // A parameter sent twice arrives as an array.
    if (typeof value !== 'string') {
      throw new RequestInputError(`${name} must be sent once`)
    }
  }

  const { date, season } = parameters as { date?: string, season?: string }
  if (date) {
    const year = Number(toKboDate(date).slice(0, 4))
    const lastSeason = Number(toKboDate().slice(0, 4)) + 1
    if (year < FIRST_SEASON || year > lastSeason) {
      throw new KboDateInputError(date)
    }
  }

  if (season !== undefined && !/^\d{4}$/.test(season)) {
    throw new RequestInputError('season must be a four-digit year')
  }
}
