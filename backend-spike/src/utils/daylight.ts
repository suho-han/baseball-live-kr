import type { Daylight } from '../models/normalizedGame.js'

const MINUTE_MS = 60_000
const DAY_MS = 24 * 60 * MINUTE_MS
const KOREA_OFFSET_MS = 9 * 60 * MINUTE_MS
/** The sky is drawn as sunset from 30 minutes before to 30 minutes after the sun sets. */
const SUNSET_HALF_WIDTH_MS = 30 * MINUTE_MS
/** Altitude of the sun's centre at sunrise and sunset, with refraction. */
const HORIZON_DEGREES = -0.833

const toRadians = (degrees: number) => degrees * Math.PI / 180
const toDegrees = (radians: number) => radians * 180 / Math.PI

/** Sunrise and sunset of the Korean calendar day that contains `at` (NOAA solar equations). */
export function sunTimes(at: Date, latitude: number, longitude: number): { sunrise: Date, sunset: Date } {
  const koreanDayStart = Math.floor((at.getTime() + KOREA_OFFSET_MS) / DAY_MS) * DAY_MS - KOREA_OFFSET_MS
  const koreanNoon = koreanDayStart + DAY_MS / 2
  const century = (koreanNoon / DAY_MS + 2440587.5 - 2451545) / 36525

  const meanLongitude = (280.46646 + century * (36000.76983 + century * 0.0003032)) % 360
  const meanAnomaly = toRadians(357.52911 + century * (35999.05029 - 0.0001537 * century))
  const eccentricity = 0.016708634 - century * (0.000042037 + 0.0000001267 * century)
  const center = Math.sin(meanAnomaly) * (1.914602 - century * (0.004817 + 0.000014 * century))
    + Math.sin(2 * meanAnomaly) * (0.019993 - 0.000101 * century)
    + Math.sin(3 * meanAnomaly) * 0.000289
  const ascendingNode = toRadians(125.04 - 1934.136 * century)
  const apparentLongitude = toRadians(meanLongitude + center - 0.00569 - 0.00478 * Math.sin(ascendingNode))
  const obliquity = toRadians(23.439291 - 0.0130042 * century + 0.00256 * Math.cos(ascendingNode))
  const declination = Math.asin(Math.sin(obliquity) * Math.sin(apparentLongitude))

  const y = Math.tan(obliquity / 2) ** 2
  const meanLongitudeRadians = toRadians(meanLongitude)
  const equationOfTimeMinutes = 4 * toDegrees(
    y * Math.sin(2 * meanLongitudeRadians)
    - 2 * eccentricity * Math.sin(meanAnomaly)
    + 4 * eccentricity * y * Math.sin(meanAnomaly) * Math.cos(2 * meanLongitudeRadians)
    - 0.5 * y * y * Math.sin(4 * meanLongitudeRadians)
    - 1.25 * eccentricity * eccentricity * Math.sin(2 * meanAnomaly)
  )

  const latitudeRadians = toRadians(latitude)
  const hourAngleDegrees = toDegrees(Math.acos(
    Math.cos(toRadians(90 - HORIZON_DEGREES)) / (Math.cos(latitudeRadians) * Math.cos(declination))
    - Math.tan(latitudeRadians) * Math.tan(declination)
  ))
  const solarNoon = koreanDayStart + (720 - 4 * longitude - equationOfTimeMinutes) * MINUTE_MS + KOREA_OFFSET_MS
  const halfDay = 4 * hourAngleDegrees * MINUTE_MS

  return {
    sunrise: new Date(solarNoon - halfDay),
    sunset: new Date(solarNoon + halfDay)
  }
}

export function daylightAt(at: Date, latitude: number, longitude: number): Daylight {
  const { sunrise, sunset } = sunTimes(at, latitude, longitude)
  const time = at.getTime()

  if (time < sunrise.getTime() || time > sunset.getTime() + SUNSET_HALF_WIDTH_MS) {
    return 'night'
  }

  return time >= sunset.getTime() - SUNSET_HALF_WIDTH_MS ? 'sunset' : 'day'
}
