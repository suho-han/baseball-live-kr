import type { NormalizedGame } from '../models/normalizedGame.js'
import { defaultPlaySources, loadPlays } from './playSources.js'
import type { PlaySource } from './playSources.js'

export async function enrichPreviousAtBatResult(
  game: NormalizedGame,
  kboDate: string,
  sources: readonly PlaySource[] = defaultPlaySources
): Promise<NormalizedGame> {
  if (game.date !== kboDate || game.status !== 'live' || game.gameId.trim().length === 0) {
    return game
  }

  const loaded = await loadPlays(game, kboDate, sources)
  if (!loaded) {
    return game
  }

  return {
    ...game,
    recentPlay: loaded.recentPlay,
    ...(loaded.defense ? { defense: loaded.defense } : {}),
    ...(loaded.lineups ? { lineups: loaded.lineups } : {}),
    ...(loaded.boxScore ? { boxScore: loaded.boxScore } : {}),
    ...(loaded.runners ? { runners: loaded.runners } : {}),
    playLog: loaded.plays.length > 0 ? { source: loaded.source, plays: loaded.plays } : null
  }
}
