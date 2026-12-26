import type { Defense, NormalizedGame } from '../models/normalizedGame.js'
import { newestHalf, parseBoxScorePitcher, parseBoxScoreSlots } from './liveTextPage.js'

const FIELDERS = {
  catcher: '2',
  first: '3',
  second: '4',
  third: '5',
  short: '6',
  left: '7',
  center: '8',
  right: '9'
} as const

/** Fielders of the team not batting. A position stays null unless exactly one player holds it. */
export function mapDefense(html: string, game: NormalizedGame): Defense | null {
  if (!game.inning) {
    return null
  }

  // Around a change of sides the game list and this page can disagree. Wait until both show the same half-inning.
  const page = newestHalf(html)
  if (page?.inning !== game.inning.number || page.half !== game.inning.half) {
    return null
  }

  const team = game.inning.half === 'top' ? game.homeTeam : game.awayTeam
  const slots = parseBoxScoreSlots(html, team.name)
  if (!slots) {
    return null
  }

  const at = (position: string) => {
    const players = slots.filter((slot) => slot.position === position)
    return players.length === 1 ? players[0]?.name ?? null : null
  }

  // The game list and this page are fetched separately, so they can differ during a pitching change.
  const pitcher = parseBoxScorePitcher(html, team.name)

  return {
    teamId: team.id,
    pitcher: pitcher === game.current?.pitcher ? pitcher : null,
    catcher: at(FIELDERS.catcher),
    first: at(FIELDERS.first),
    second: at(FIELDERS.second),
    third: at(FIELDERS.third),
    short: at(FIELDERS.short),
    left: at(FIELDERS.left),
    center: at(FIELDERS.center),
    right: at(FIELDERS.right)
  }
}
