export class KboDateInputError extends Error {
  constructor(input: string) {
    super(`invalid date format: ${input}`)
    this.name = 'KboDateInputError'
  }
}

function dateInKorea(date: Date): string {
  const parts = new Intl.DateTimeFormat('en-US', {
    timeZone: 'Asia/Seoul',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit'
  }).formatToParts(date)
  const value = (type: string) => parts.find((part) => part.type === type)?.value

  return `${value('year')}-${value('month')}-${value('day')}`
}

export function normalizeInputDate(input?: string, now: Date = new Date()): string {
  if (!input) {
    return dateInKorea(now)
  }

  const digits = input.replace(/[^0-9]/g, '')
  if (digits.length !== 8) {
    throw new KboDateInputError(input)
  }

  const date = `${digits.slice(0, 4)}-${digits.slice(4, 6)}-${digits.slice(6, 8)}`
  const parsed = new Date(`${date}T00:00:00Z`)
  if (Number.isNaN(parsed.getTime()) || parsed.toISOString().slice(0, 10) !== date) {
    throw new KboDateInputError(input)
  }

  return date
}

export function toKboDate(input?: string, now?: Date): string {
  return normalizeInputDate(input, now).replaceAll('-', '')
}

export function shiftKboDate(kboDate: string, days: number): string {
  const normalized = toKboDate(kboDate)
  const date = new Date(Date.UTC(
    Number(normalized.slice(0, 4)),
    Number(normalized.slice(4, 6)) - 1,
    Number(normalized.slice(6, 8)) + days
  ))
  return [
    String(date.getUTCFullYear()).padStart(4, '0'),
    String(date.getUTCMonth() + 1).padStart(2, '0'),
    String(date.getUTCDate()).padStart(2, '0')
  ].join('')
}

/** Chronological KBO dates ending at `endKboDate`, inclusive. */
export function kboDateWindow(endKboDate: string, days: number): string[] {
  const normalizedEnd = toKboDate(endKboDate)
  const count = Number.isFinite(days) ? Math.max(1, Math.trunc(days)) : 1
  return Array.from({ length: count }, (_, index) => shiftKboDate(normalizedEnd, index - (count - 1)))
}

/** Game start times come as `2026-06-13T18:30:00+09:00` or, from KBO, `20260613T18:30:00+09:00`, which Date.parse rejects. */
export function parseStartTime(value: string | null | undefined): Date | null {
  const trimmed = value?.trim()
  if (!trimmed) {
    return null
  }

  const compactMatch = /^(\d{4})(\d{2})(\d{2})T(\d{2}:\d{2}:\d{2})([+-]\d{2}:\d{2})$/.exec(trimmed)
  if (compactMatch) {
    const [, year, month, day, time, offset] = compactMatch
    const timestamp = Date.parse(`${year}-${month}-${day}T${time}${offset}`)
    return Number.isNaN(timestamp) ? null : new Date(timestamp)
  }

  const timestamp = Date.parse(trimmed)
  return Number.isNaN(timestamp) ? null : new Date(timestamp)
}
