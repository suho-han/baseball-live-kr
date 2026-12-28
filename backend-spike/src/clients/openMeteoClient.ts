import { z } from 'zod'

import type { WeatherCondition } from '../models/normalizedGame.js'

const BASE_URL = 'https://api.open-meteo.com/v1/forecast'
const TIMEOUT_MS = 5_000

export const OPEN_METEO_ATTRIBUTION = {
  text: 'Weather data by Open-Meteo.com',
  url: 'https://open-meteo.com/'
}

const locationSchema = z.object({
  current: z.object({
    time: z.number(),
    weather_code: z.number()
  })
})

export interface CurrentCondition {
  readonly condition: WeatherCondition | null
  readonly observedAt: string
}

/** Groups WMO weather codes as listed in https://open-meteo.com/en/docs. */
export function conditionFromWeatherCode(code: number): WeatherCondition | null {
  if (code === 0 || code === 1) return 'clear'
  if (code === 2) return 'partlyCloudy'
  if (code === 3 || code === 45 || code === 48) return 'cloudy'
  if ((code >= 71 && code <= 77) || code === 85 || code === 86) return 'snow'
  if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82) || (code >= 95 && code <= 99)) return 'rain'
  return null
}

/** Fetches every location in one request. Results keep the order of `locations`. */
export async function fetchCurrentConditions(
  locations: ReadonlyArray<{ readonly latitude: number, readonly longitude: number }>
): Promise<CurrentCondition[]> {
  const url = new URL(BASE_URL)
  url.searchParams.set('latitude', locations.map((location) => location.latitude).join(','))
  url.searchParams.set('longitude', locations.map((location) => location.longitude).join(','))
  url.searchParams.set('current', 'weather_code')
  url.searchParams.set('timeformat', 'unixtime')

  const response = await fetch(url, { signal: AbortSignal.timeout(TIMEOUT_MS) })
  if (!response.ok) {
    throw new Error(`Open-Meteo returned HTTP ${response.status}`)
  }

  // One location comes back as an object, several as an array.
  const json: unknown = await response.json()
  const results = z.array(locationSchema).length(locations.length).parse(Array.isArray(json) ? json : [json])

  return results.map(({ current }) => ({
    condition: conditionFromWeatherCode(current.weather_code),
    observedAt: new Date(current.time * 1000).toISOString()
  }))
}
