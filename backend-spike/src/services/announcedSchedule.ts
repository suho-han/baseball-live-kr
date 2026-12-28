import { ANNOUNCED_ON, ANNOUNCED_SEASON, announcedSeries, homeVenues } from '../data/announcedSchedule2027.js'
import { mapScheduledGame } from '../mappers/gameMapper.js'
import { mapTeamNameToId } from '../mappers/teamIdMapper.js'
import type { ScheduleGameInfo } from '../mappers/scheduleMapper.js'
import type { NormalizedGame } from '../models/normalizedGame.js'

const ONE_DAY_MS = 86_400_000

function datesBetween(start: string, end: string): string[] {
  const dates: string[] = []
  const last = Date.parse(`${ANNOUNCED_SEASON}-${end}T00:00:00Z`)
  for (let time = Date.parse(`${ANNOUNCED_SEASON}-${start}T00:00:00Z`); time <= last; time += ONE_DAY_MS) {
    dates.push(new Date(time).toISOString().slice(0, 10).replaceAll('-', ''))
  }
  return dates
}

function announcedGame(date: string, away: string, home: string): ScheduleGameInfo {
  const awayId = mapTeamNameToId(away)
  const homeId = mapTeamNameToId(home)
  const venue = homeVenues[home]
  if (!awayId || !homeId || !venue) {
    throw new Error(`unknown team in the announced schedule: ${away}-${home}`)
  }

  return {
    gameId: `${date}${awayId}${homeId}0`,
    date,
    awayTeam: { id: awayId, name: away },
    homeTeam: { id: homeId, name: home },
    startTime: null,
    venue,
    broadcastChannels: ['-'],
    note: null,
    links: { gameCenter: null, preview: null, review: null, highlight: null },
    statusHint: null
  }
}

export const announcedGames: readonly ScheduleGameInfo[] = announcedSeries.flatMap(([start, end, matchups]) => (
  datesBetween(start, end).flatMap((date) => matchups.split(', ').map((matchup) => {
    const [away, home] = matchup.split('-')
    return announcedGame(date, away, home)
  }))
))

/**
 * The next month with announced games, for when KBO has nothing left after `kboDate` in the loaded month,
 * such as in the off-season. KBO's own games always win over the announced ones.
 */
export function announcedGamesAhead(kboDate: string, loadedGames: readonly NormalizedGame[]): NormalizedGame[] {
  if (kboDate < ANNOUNCED_ON || loadedGames.some((game) => game.date > kboDate)) {
    return []
  }

  const isDayLoaded = loadedGames.some((game) => game.date === kboDate)
  const ahead = announcedGames.filter((game) => (isDayLoaded ? game.date > kboDate : game.date >= kboDate))
  const nextMonth = ahead[0]?.date.slice(0, 6)
  return ahead.filter((game) => game.date.startsWith(nextMonth)).map((game) => mapScheduledGame(game))
}
