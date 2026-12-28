import type { LineupPitcher, Lineups, NormalizedGame, TeamLineup } from '../models/normalizedGame.js'
import { parseBoxScorePitcher, parseBoxScoreSlots, parseStatTables } from './liveTextPage.js'
import type { BoxScoreSlot, StatTable } from './liveTextPage.js'
import { classifyOutcome } from './plateAppearanceMapper.js'
import { parsePlayDrafts } from './playLogMapper.js'
import type { PlayDraft } from './playLogMapper.js'

const NOT_AN_AT_BAT = new Set(['walk', 'hitByPitch', 'interference', 'sacrifice'])

/**
 * A batter's results today, read from the whole page because the play log keeps only the newest plays.
 * They count only when they agree with the official at-bats: the text can trail the table.
 */
function resultsToday(batter: BoxScoreSlot, plays: readonly PlayDraft[]): string[] | null {
  const results = plays.filter((play) => play.batter === batter.name).map((play) => play.result)
  const atBats = results.filter((result) => !NOT_AN_AT_BAT.has(classifyOutcome(result))).length
  return batter.atBats === atBats ? results : null
}

function pitcherLine(name: string, table: StatTable | undefined): LineupPitcher {
  const rows = table?.rows.filter((row) => row[0] === name) ?? []
  const value = (column: string): number | null => {
    const cell = rows.length === 1 ? rows[0]?.[table?.columns.indexOf(column) ?? -1] : undefined
    return cell !== undefined && /^\d+$/.test(cell) ? Number(cell) : null
  }
  return { name, pitches: value('투구'), strikeouts: value('삼진') }
}

/** Batting order and pitcher of both teams as the box score lists them now, or null when neither table is usable. */
export function mapLineups(html: string, game: NormalizedGame): Lineups | null {
  const pitching = parseStatTables(html, '투수')
  const plays = parsePlayDrafts(html).filter((play) => play.kind === 'atBat')
  const lineup = (teamName: string, side: 0 | 1): TeamLineup | null => {
    const batters = parseBoxScoreSlots(html, teamName)
    const half = side === 0 ? 'top' : 'bottom'
    const turns = plays.filter((play) => play.half === half)
    const pitcher = parseBoxScorePitcher(html, teamName)
    return batters && {
      batters: [...batters]
        .sort((lhs, rhs) => lhs.battingOrder - rhs.battingOrder)
        .map((batter) => ({ ...batter, results: resultsToday(batter, turns) })),
      pitcher: pitcher === null ? null : pitcherLine(pitcher, pitching.length === 2 ? pitching[side] : undefined)
    }
  }

  const away = lineup(game.awayTeam.name, 0)
  const home = lineup(game.homeTeam.name, 1)
  return away || home ? { away, home } : null
}
