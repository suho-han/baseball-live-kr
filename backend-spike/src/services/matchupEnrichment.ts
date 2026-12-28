import { isDatabaseDisabled } from '../db/database.js'
import { getMatchupRecord } from '../repositories/plateAppearanceRepository.js'
import type { NormalizedGame } from '../models/normalizedGame.js'

/** Adds the stored record of the batter and pitcher now facing each other. Sends no request. */
export function attachMatchup(game: NormalizedGame): NormalizedGame {
  const { current, inning } = game
  if (game.status !== 'live' || !inning || !current?.batter || !current.pitcher || isDatabaseDisabled()) {
    return game
  }

  const [batting, pitching] = inning.half === 'top' ? [game.awayTeam, game.homeTeam] : [game.homeTeam, game.awayTeam]
  try {
    const matchup = getMatchupRecord(
      { name: current.batter, teamId: batting.id, playerId: current.batterId ?? null },
      { name: current.pitcher, teamId: pitching.id, playerId: current.pitcherId ?? null },
      game.date
    )
    return { ...game, current: { ...current, matchup } }
  } catch (error) {
    // A database problem must not take down the live score, but it should be visible.
    console.warn('matchup lookup failed', error instanceof Error ? error.message : error)
    return game
  }
}
