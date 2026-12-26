import { fetchCurrentConditions, OPEN_METEO_ATTRIBUTION } from '../clients/openMeteoClient.js'
import { findBallparkLocation } from '../data/ballparkLocations.js'
import { daylightAt } from '../utils/daylight.js'
import { parseStartTime } from '../utils/date.js'
import type { BallparkLocation } from '../data/ballparkLocations.js'
import type { GameWeather, NormalizedGame, WeatherCondition } from '../models/normalizedGame.js'

const MINUTE_MS = 60_000
const REFRESH_INTERVAL_MS = 15 * MINUTE_MS
const RETRY_INTERVAL_MS = 3 * MINUTE_MS
/** After this long without a successful fetch the weather is dropped instead of shown as current. */
const MAX_AGE_MS = 45 * MINUTE_MS
/** Weather is only looked up from 3 hours before the first pitch to 6 hours after it. */
const LEAD_MS = 3 * 60 * MINUTE_MS
const TAIL_MS = 6 * 60 * MINUTE_MS

interface StoredWeather {
  readonly condition: WeatherCondition
  readonly observedAt: string
  readonly fetchedAt: number
}

const weatherByBallpark = new Map<string, StoredWeather>()
const nextFetchAt = new Map<string, number>()

function isWeatherDisabled(): boolean {
  return process.env.BASEBALL_LIVE_KR_WEATHER_DISABLED === '1'
}

function openAirLocation(game: NormalizedGame, now: number): BallparkLocation | null {
  const startTime = parseStartTime(game.startTime)?.getTime() ?? Number.NaN
  if (!(now >= startTime - LEAD_MS && now <= startTime + TAIL_MS)) {
    return null
  }

  const location = findBallparkLocation(game.venue)
  return location?.dome ? null : location
}

async function refresh(locations: readonly BallparkLocation[], now: number): Promise<void> {
  // Reserving the next attempt first also keeps concurrent requests from fetching the same ballpark.
  for (const location of locations) {
    nextFetchAt.set(location.key, now + RETRY_INTERVAL_MS)
  }

  try {
    const conditions = await fetchCurrentConditions(locations)
    locations.forEach((location, index) => {
      const { condition, observedAt } = conditions[index]
      if (condition === null) {
        weatherByBallpark.delete(location.key)
      } else {
        weatherByBallpark.set(location.key, { condition, observedAt, fetchedAt: now })
      }
      nextFetchAt.set(location.key, now + REFRESH_INTERVAL_MS)
    })
  } catch {
    // Weather is decoration: keep the last value until MAX_AGE_MS and try again after RETRY_INTERVAL_MS.
  }
}

function currentWeather(location: BallparkLocation, now: number): GameWeather | null {
  const stored = weatherByBallpark.get(location.key)
  if (!stored || now - stored.fetchedAt > MAX_AGE_MS) {
    return null
  }

  return {
    ballpark: location.key,
    condition: stored.condition,
    daylight: daylightAt(new Date(now), location.latitude, location.longitude),
    observedAt: stored.observedAt,
    attribution: OPEN_METEO_ATTRIBUTION
  }
}

/**
 * Adds the stored ballpark weather to each game. Never waits for the weather source: a refresh that is
 * due runs in the background and its result shows up in a later response.
 */
export function attachBallparkWeather(games: readonly NormalizedGame[]): NormalizedGame[] {
  if (isWeatherDisabled()) {
    return games.map((game) => ({ ...game, weather: null }))
  }

  const now = Date.now()
  const locations = games.map((game) => openAirLocation(game, now))
  const due = new Set(locations.filter((location) => (
    location !== null && now >= (nextFetchAt.get(location.key) ?? 0)
  )) as BallparkLocation[])
  if (due.size > 0) {
    void refresh([...due], now)
  }

  return games.map((game, index) => {
    const location = locations[index]
    return { ...game, weather: location ? currentWeather(location, now) : null }
  })
}

export function clearBallparkWeatherForTests(): void {
  weatherByBallpark.clear()
  nextFetchAt.clear()
}
