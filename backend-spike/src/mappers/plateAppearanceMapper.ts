import { chronologicalLines, parseBoxScorePitcher, parseInningHeader } from './liveTextPage.js'
import type { InningHalf } from './liveTextPage.js'

export type PlateAppearanceOutcome =
  | 'single' | 'double' | 'triple' | 'homeRun'
  | 'walk' | 'hitByPitch' | 'interference' | 'sacrifice'
  | 'strikeout' | 'out'
  /** The sentence could not be read. Stored, but left out of every total. */
  | 'unknown'

export interface PlateAppearance extends InningHalf {
  /** Position inside the half-inning, from 1. */
  sequence: number
  batter: string
  /** Null when the text does not prove who was pitching. */
  pitcher: string | null
  outcome: PlateAppearanceOutcome
  text: string
}

interface PitchingChange { from: string | null, to: string }
type TeamEvent = { inning: number } & ({ change: PitchingChange } | { appearance: PlateAppearance })

const RESULT_LINE = /^([가-힣A-Za-z0-9.·-]{1,25})\s*:\s*(\S.*)$/
const PITCHING_CHANGE = /^(?:(투수)\s+)?([^:]+?)\s*:\s*투수\s+(\S+)\s*\(으\)로 교체$/
const GAME_END = /^경기\s*종료$/
const NOT_A_RESULT = /\(으\)로 교체$|수비위치 변경/
const NON_BATTER_LABEL = /^(?:승리투수|패전투수|무승부투수|세이브(?:투수)?|홀드(?:투수)?|주심|심판)$/

// Order matters: a sacrifice or strikeout sentence can also contain "아웃".
const OUTCOMES: ReadonlyArray<readonly [RegExp, PlateAppearanceOutcome]> = [
  [/희생/, 'sacrifice'],
  [/타격\s*방해/, 'interference'],
  [/삼진|낫\s*아웃/, 'strikeout'],
  [/볼넷|고의\s*4구|고의사구/, 'walk'],
  [/몸에 맞는|사구/, 'hitByPitch'],
  [/홈런/, 'homeRun'],
  [/3루타/, 'triple'],
  [/2루타/, 'double'],
  [/1루타|안타/, 'single'],
  [/땅볼|플라이|뜬공|직선타|라인드라이브|번트|병살|삼중살|실책|야수선택|아웃/, 'out']
]

export function classifyOutcome(text: string): PlateAppearanceOutcome {
  // The parenthesised part describes the fielding, not the result.
  const result = text.replace(/\([^()]*\)/g, '')
  return OUTCOMES.find(([pattern]) => pattern.test(result))?.[1] ?? 'unknown'
}

/**
 * Works out who was pitching from the changes before and after each plate appearance.
 * `innings` are the innings on the page for this half: a missing one can hide a change.
 */
function assignPitchers(events: readonly TeamEvent[], innings: ReadonlySet<number>, onlyPitcher: string | null): void {
  const hasEveryInning = (from: number, to: number): boolean => {
    for (let inning = from; inning <= to; inning += 1) {
      if (!innings.has(inning)) {
        return false
      }
    }
    return true
  }
  const changes = events.flatMap((event, index) => 'change' in event ? [{ index, inning: event.inning, ...event.change }] : [])
  events.forEach((event, index) => {
    if (!('appearance' in event)) {
      return
    }

    const previous = changes.filter((change) => change.index < index).at(-1)
    const next = changes.find((change) => change.index > index)
    const arrived = previous?.to ?? null
    const left = next?.from ?? null
    if (changes.length === 0) {
      event.appearance.pitcher = onlyPitcher
    } else if (arrived && left) {
      // A mismatch means a change is missing from the text. A match holds even across a missing
      // inning, because a pitcher who left cannot return.
      event.appearance.pitcher = arrived === left ? arrived : null
    } else if (previous && arrived) {
      event.appearance.pitcher = hasEveryInning(previous.inning, event.inning) ? arrived : null
    } else if (next && left) {
      event.appearance.pitcher = hasEveryInning(event.inning, next.inning) ? left : null
    }
  })
}

/** True when no half-inning is missing between the first one and the last one on the page. */
function isUnbroken(halves: readonly InningHalf[]): boolean {
  return halves.every(({ inning, half }, index) => inning === Math.floor(index / 2) + 1 && half === (index % 2 === 0 ? 'top' : 'bottom'))
}

export interface LiveTextGame {
  /** Half-innings on the page in playing order. */
  halves: InningHalf[]
  appearances: PlateAppearance[]
}

/**
 * Reads every plate appearance from the KBO live text, oldest first.
 * Lines whose half-inning header is missing are ignored, so each half-inning returned here is
 * complete from its first batter and can replace a stored one.
 */
export function parsePlateAppearances(html: string, teamNames: { away: string, home: string }): LiveTextGame {
  const events: { top: TeamEvent[], bottom: TeamEvent[] } = { top: [], bottom: [] }
  const halves: InningHalf[] = []
  const appearances: PlateAppearance[] = []
  let section = null as InningHalf | null
  let last = null as PlateAppearance | null
  let sequence = 0
  let ended = false

  for (const line of chronologicalLines(html)) {
    const header = parseInningHeader(line)
    if (header) {
      // A header can be repeated; the batters keep counting from where they were.
      if (section?.inning !== header.inning || section.half !== header.half) {
        halves.push(header)
        section = header
        last = null
        sequence = 0
      }
      continue
    }
    if (!section) {
      continue
    }
    if (GAME_END.test(line)) {
      ended = true
      continue
    }

    const change = PITCHING_CHANGE.exec(line)
    if (change?.[2] && change[3]) {
      events[section.half].push({ inning: section.inning, change: { from: change[1] ? change[2] : null, to: change[3] } })
      continue
    }

    const result = RESULT_LINE.exec(line)
    if (!result?.[1] || !result[2] || NOT_A_RESULT.test(line) || NON_BATTER_LABEL.test(result[1])) {
      continue
    }

    const outcome = classifyOutcome(result[2])
    if (last?.batter === result[1]) {
      // Nobody bats twice in a row: this is a repeat or a corrected call.
      if (outcome !== 'unknown') {
        last.outcome = outcome
        last.text = result[2]
      }
      continue
    }

    sequence += 1
    last = { ...section, sequence, batter: result[1], pitcher: null, outcome, text: result[2] }
    appearances.push(last)
    events[section.half].push({ inning: section.inning, appearance: last })
  }

  // A team that never changed its pitcher used only the one in its box score, which names the latest pitcher.
  // That needs the whole game: a change can also be in innings missing from the end.
  // The home team pitches in the top half.
  const complete = ended && isUnbroken(halves)
  const inningsOf = (half: InningHalf['half']): Set<number> =>
    new Set(halves.filter((item) => item.half === half).map((item) => item.inning))
  assignPitchers(events.top, inningsOf('top'), complete ? parseBoxScorePitcher(html, teamNames.home) : null)
  assignPitchers(events.bottom, inningsOf('bottom'), complete ? parseBoxScorePitcher(html, teamNames.away) : null)
  return { halves, appearances }
}
