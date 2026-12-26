import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

import { conditionFromWeatherCode } from '../src/clients/openMeteoClient.js'
import { ballparkLocations, findBallparkLocation } from '../src/data/ballparkLocations.js'
import { makeTestLiveGame } from '../src/fixtures/testLiveGame.js'
import { mapGame, mapScheduledGame } from '../src/mappers/gameMapper.js'
import { attachBallparkWeather, clearBallparkWeatherForTests } from '../src/services/ballparkWeather.js'
import { daylightAt, sunTimes } from '../src/utils/daylight.js'
import type { NormalizedGame } from '../src/models/normalizedGame.js'

const MINUTE_MS = 60_000
const NOW = new Date('2026-06-13T19:00:00+09:00')
const mockFetch = vi.fn<typeof fetch>()

function game(venue: string, overrides: Partial<NormalizedGame> = {}): NormalizedGame {
  return { ...makeTestLiveGame('20260613'), gameId: venue, venue, ...overrides }
}

function current(code: number) {
  return { current: { time: NOW.getTime() / 1000, interval: 900, weather_code: code } }
}

function respondWith(body: unknown, status = 200): void {
  mockFetch.mockImplementation(async () => new Response(JSON.stringify(body), { status }))
}

/** Lets the background refresh settle without moving the clock. */
const settle = () => vi.advanceTimersByTimeAsync(0)

describe('ballpark weather', () => {
  beforeEach(() => {
    vi.useFakeTimers({ now: NOW })
    vi.stubGlobal('fetch', mockFetch)
    mockFetch.mockReset()
    clearBallparkWeatherForTests()
  })

  afterEach(() => {
    vi.useRealTimers()
    vi.unstubAllGlobals()
    vi.unstubAllEnvs()
  })

  it('answers without waiting for the source and includes the weather in the next response', async () => {
    respondWith([current(63), current(0)])
    const games = [game('대전'), game('사직')]

    expect(attachBallparkWeather(games).map(({ weather }) => weather)).toEqual([null, null])
    await settle()

    expect(attachBallparkWeather(games).map(({ weather }) => weather)).toEqual([
      {
        ballpark: 'daejeon',
        condition: 'rain',
        daylight: 'day',
        observedAt: NOW.toISOString(),
        attribution: { text: 'Weather data by Open-Meteo.com', url: 'https://open-meteo.com/' }
      },
      expect.objectContaining({ ballpark: 'sajik', condition: 'clear' })
    ])
  })

  it('looks each ballpark up once per refresh interval, in a single request', async () => {
    respondWith([current(0), current(0)])
    const games = [game('대전'), game('사직'), game('대전', { gameId: 'doubleheader' })]

    attachBallparkWeather(games)
    attachBallparkWeather(games)
    await settle()
    vi.advanceTimersByTime(14 * MINUTE_MS)
    attachBallparkWeather(games)
    expect(mockFetch).toHaveBeenCalledTimes(1)
    expect(new URL(String(mockFetch.mock.calls[0][0])).searchParams.get('latitude')).toBe('36.31625,35.194028')

    vi.advanceTimersByTime(MINUTE_MS)
    attachBallparkWeather(games)
    expect(mockFetch).toHaveBeenCalledTimes(2)
  })

  it('accepts the single-object response for one ballpark', async () => {
    respondWith(current(3))
    attachBallparkWeather([game('광주')])
    await settle()
    expect(attachBallparkWeather([game('광주')])[0].weather?.condition).toBe('cloudy')
  })

  it('accepts the compact start time of games mapped from KBO data', async () => {
    respondWith(current(63))
    const scheduled = mapScheduledGame({
      gameId: '20260613LGHH0',
      date: '20260613',
      awayTeam: { id: 'LG', name: 'LG' },
      homeTeam: { id: 'HH', name: '한화' },
      startTime: '20260613T18:30:00+09:00',
      venue: '대전',
      broadcastChannels: [],
      note: null,
      links: { gameCenter: null, preview: null, review: null, highlight: null },
      statusHint: null
    })
    const live = mapGame({
      G_ID: '20260613LGHH0',
      G_DT: '20260613',
      G_TM: '18:30',
      S_NM: '대전',
      AWAY_ID: 'LG',
      HOME_ID: 'HH',
      AWAY_NM: 'LG',
      HOME_NM: '한화'
    } as Parameters<typeof mapGame>[0])
    expect(live.startTime).toBe('20260613T18:30:00+09:00')

    attachBallparkWeather([live, scheduled])
    await settle()

    expect(attachBallparkWeather([live, scheduled]).map(({ weather }) => weather?.condition)).toEqual(['rain', 'rain'])
  })

  it('skips the dome, unknown venues, and games outside their time window', async () => {
    const results = attachBallparkWeather([
      game('고척'),
      game('도쿄돔'),
      game('대전', { startTime: null }),
      game('대전', { startTime: '2026-06-14T18:30:00+09:00' }),
      game('대전', { startTime: '2026-06-12T18:30:00+09:00' })
    ])

    expect(results.every(({ weather }) => weather === null)).toBe(true)
    expect(mockFetch).not.toHaveBeenCalled()
  })

  it.each([
    ['network error', () => mockFetch.mockRejectedValue(new TypeError('fetch failed'))],
    ['HTTP error', () => respondWith({ error: true }, 429)],
    ['unexpected body', () => respondWith({ current: {} })]
  ])('leaves the weather empty and waits before retrying after a %s', async (_name, fail) => {
    fail()
    attachBallparkWeather([game('대전')])
    await settle()

    expect(attachBallparkWeather([game('대전')])[0].weather).toBeNull()
    expect(mockFetch).toHaveBeenCalledTimes(1)

    vi.advanceTimersByTime(3 * MINUTE_MS)
    attachBallparkWeather([game('대전')])
    expect(mockFetch).toHaveBeenCalledTimes(2)
  })

  it('keeps the last value through a short outage and then drops it', async () => {
    respondWith(current(71))
    attachBallparkWeather([game('대전')])
    await settle()

    mockFetch.mockRejectedValue(new TypeError('fetch failed'))
    vi.advanceTimersByTime(45 * MINUTE_MS)
    expect(attachBallparkWeather([game('대전')])[0].weather?.condition).toBe('snow')
    vi.advanceTimersByTime(MINUTE_MS)
    expect(attachBallparkWeather([game('대전')])[0].weather).toBeNull()
  })

  it('can be turned off', () => {
    vi.stubEnv('BASEBALL_LIVE_KR_WEATHER_DISABLED', '1')
    expect(attachBallparkWeather([game('대전')])[0].weather).toBeNull()
    expect(mockFetch).not.toHaveBeenCalled()
  })
})

describe('weather code mapping', () => {
  it.each([
    [0, 'clear'], [1, 'clear'], [2, 'partlyCloudy'], [3, 'cloudy'], [45, 'cloudy'],
    [51, 'rain'], [67, 'rain'], [80, 'rain'], [95, 'rain'], [71, 'snow'], [86, 'snow'], [1000, null]
  ])('maps code %i to %s', (code, expected) => {
    expect(conditionFromWeatherCode(code)).toBe(expected)
  })
})

describe('ballpark locations', () => {
  it('covers every venue the regular season uses', () => {
    for (const venue of ['잠실', '고척', '문학', '수원', '대전', '광주', '대구', '창원', '사직']) {
      expect(findBallparkLocation(venue)).not.toBeNull()
    }
  })

  it('keeps keys unique and coordinates inside Korea', () => {
    expect(new Set(ballparkLocations.map(({ key }) => key)).size).toBe(ballparkLocations.length)
    for (const { latitude, longitude } of ballparkLocations) {
      expect(latitude).toBeGreaterThan(33)
      expect(latitude).toBeLessThan(38.7)
      expect(longitude).toBeGreaterThan(126)
      expect(longitude).toBeLessThan(130)
    }
  })
})

describe('daylight', () => {
  const seoul = [37.5665, 126.978] as const

  it('switches from day to sunset to night around the sunset time', () => {
    const at = new Date('2026-06-21T15:00:00+09:00')
    const sunset = sunTimes(at, ...seoul).sunset.getTime()
    const daylight = (minutes: number) => daylightAt(new Date(sunset + minutes * MINUTE_MS), ...seoul)

    expect([daylight(-31), daylight(-29), daylight(29), daylight(31)]).toEqual(['day', 'sunset', 'sunset', 'night'])
    expect(daylightAt(new Date('2026-06-21T04:00:00+09:00'), ...seoul)).toBe('night')
    expect(daylightAt(new Date('2026-06-22T00:30:00+09:00'), ...seoul)).toBe('night')
  })
})
