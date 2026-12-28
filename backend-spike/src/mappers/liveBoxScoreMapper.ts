import type { NormalizedGame, TeamBoxScore } from '../models/normalizedGame.js'
import type { PlayHalf } from '../models/playLog.js'
import { parseStatTables } from './liveTextPage.js'
import type { StatTable } from './liveTextPage.js'
import { parsePlayDrafts } from './playLogMapper.js'
import type { PlayDraft } from './playLogMapper.js'

type LiveBoxScore = NonNullable<NormalizedGame['boxScore']>

const HALVES = ['top', 'bottom'] as const
const HIT_BY_PITCH = /^몸에 맞는/

function runsIn(play: PlayDraft): number {
  const batterScored = play.kind === 'atBat' && /홈런|홈인/.test(play.result)
  return play.runners.filter((runner) => runner.scored).length + (batterScored ? 1 : 0)
}

function total(table: StatTable | undefined, column: string): number | null {
  const index = table?.columns.indexOf(column) ?? -1
  const cells = table?.rows.map((row) => row[index] ?? '') ?? []
  return index > 0 && cells.length >= 9 && cells.every((cell) => /^\d+$/.test(cell))
    ? cells.reduce((sum, cell) => sum + Number(cell), 0)
    : null
}

/**
 * Runs per inning counted from the live text, plus team hits, errors, and walks added up from the batting tables.
 *
 * The live text page has no linescore, so the count is kept only when it agrees with the official score.
 * The page can trail the game list right after a run: then the half-inning being played stays empty and the
 * finished ones are kept, as long as the team in the field still adds up exactly.
 */
export function mapLiveBoxScore(html: string, game: NormalizedGame): LiveBoxScore | null {
  if (!game.inning || !game.boxScore) {
    return null
  }

  const plays = parsePlayDrafts(html)
  const batting = parseStatTables(html, '타자')
  const team = (side: 'away' | 'home'): TeamBoxScore => {
    const table = batting.length === 2 ? batting[side === 'away' ? 0 : 1] : undefined
    const half: PlayHalf = side === 'away' ? 'top' : 'bottom'
    const walks = total(table, '볼넷')
    // KBO's B column counts batters hit by a pitch as well.
    const hitBatters = plays.filter((play) => play.half === half && HIT_BY_PITCH.test(play.result)).length
    return {
      runs: game.score[side],
      hits: total(table, '안타'),
      errors: total(table, '실책'),
      walks: walks === null ? null : walks + hitBatters
    }
  }

  return { away: team('away'), home: team('home'), linescore: mapLinescore(plays, game) }
}

function mapLinescore(plays: readonly PlayDraft[], game: NormalizedGame): LiveBoxScore['linescore'] {
  const current = game.inning
  if (!current || !plays.some((play) => play.inning !== null)) {
    return []
  }

  const runs = (half: PlayHalf, inning: number) => plays
    .filter((play) => play.half === half && play.inning === inning)
    .reduce((sum, play) => sum + runsIn(play), 0)
  const played = (half: PlayHalf) => (
    half === 'bottom' && current.half === 'top' ? current.number - 1 : current.number
  )
  const reachedCurrentHalf = plays.some((play) => play.inning === current.number && play.half === current.half)
  const values = { top: [] as Array<number | null>, bottom: [] as Array<number | null> }

  for (const half of HALVES) {
    const counted = Array.from({ length: played(half) }, (_, index) => runs(half, index + 1))
    const sum = counted.reduce((lhs, rhs) => lhs + rhs, 0)
    const score = half === 'top' ? game.score.away : game.score.home
    if (sum !== score) {
      // The missing run belongs to the current half-inning only if the page already covers that far.
      if (half !== current.half || sum > score || !reachedCurrentHalf) {
        return []
      }
      values[half] = [...counted.slice(0, -1), null]
    } else {
      values[half] = counted
    }
  }

  return Array.from({ length: current.number }, (_, index) => ({
    inning: index + 1,
    away: values.top[index] ?? null,
    home: values.bottom[index] ?? null
  }))
}
