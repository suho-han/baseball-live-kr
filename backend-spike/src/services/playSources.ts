import { fetchKboLiveTextView } from '../clients/kboClient.js'
import { mapDefense } from '../mappers/defenseMapper.js'
import { mapLiveBoxScore } from '../mappers/liveBoxScoreMapper.js'
import { mapLineups } from '../mappers/lineupMapper.js'
import { parsePreviousAtBatResult } from '../mappers/liveTextMapper.js'
import { parseKboPlays } from '../mappers/playLogMapper.js'
import { nameRunners } from '../mappers/runnerMapper.js'
import type { BaseRunners, Defense, Lineups, NormalizedGame } from '../models/normalizedGame.js'
import type { Play, PlaySourceId } from '../models/playLog.js'

export interface PlaySourceResult {
  readonly recentPlay: string | null
  readonly plays: Play[]
  readonly runners?: BaseRunners | null
  readonly defense?: Defense | null
  readonly lineups?: Lineups | null
  readonly boxScore?: NormalizedGame['boxScore']
}

export interface PlaySource {
  readonly id: PlaySourceId
  fetchPlays(game: NormalizedGame, kboDate: string): Promise<PlaySourceResult>
}

export interface LoadedPlays extends PlaySourceResult {
  readonly source: PlaySourceId
}

const kboPlaySource: PlaySource = {
  id: 'kbo-official',
  async fetchPlays(game, kboDate) {
    const html = await fetchKboLiveTextView({
      gameId: game.gameId,
      gyear: kboDate.slice(0, 4)
    })
    return {
      recentPlay: parsePreviousAtBatResult(html),
      plays: parseKboPlays(html),
      runners: nameRunners(html, game),
      defense: mapDefense(html, game),
      lineups: mapLineups(html, game),
      boxScore: mapLiveBoxScore(html, game)
    }
  }
}

/** Highest priority first. Add a source here only after its use has been approved. */
export const defaultPlaySources: readonly PlaySource[] = [kboPlaySource]

function halfOrder(inning: number, half: 'top' | 'bottom'): number {
  return inning * 2 + (half === 'bottom' ? 1 : 0)
}

/** More than one half-inning behind the scoreboard. One is normal just after sides change. */
function isBehind(game: NormalizedGame, plays: readonly Play[]): boolean {
  const newest = plays.find((play) => play.inning !== null && play.half !== null)
  if (!game.inning || !newest || newest.inning === null || newest.half === null) {
    return false
  }

  return halfOrder(game.inning.number, game.inning.half) - halfOrder(newest.inning, newest.half) > 1
}

/**
 * Uses one source per response and never mixes sentences from two sources, so a play cannot appear twice.
 * Falls through on failure, no plays, or stale plays; then settles for the best answer it did get.
 * Returns null only when every source failed.
 */
export async function loadPlays(
  game: NormalizedGame,
  kboDate: string,
  sources: readonly PlaySource[] = defaultPlaySources
): Promise<LoadedPlays | null> {
  let behind: LoadedPlays | null = null
  let empty: LoadedPlays | null = null

  for (const source of sources) {
    try {
      const loaded = { source: source.id, ...await source.fetchPlays(game, kboDate) }
      if (loaded.plays.length === 0) {
        empty ??= loaded
      } else if (isBehind(game, loaded.plays)) {
        behind ??= loaded
      } else {
        return loaded
      }
    } catch (error) {
      if (!(error instanceof Error)) {
        throw error
      }
    }
  }

  return behind ?? empty
}
