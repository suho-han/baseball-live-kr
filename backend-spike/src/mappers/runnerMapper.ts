import type { NormalizedGame, BaseRunner, BaseRunners } from '../models/normalizedGame.js'
import { parseBattedBall } from './battedBallMapper.js'
import { chronologicalLines, parseBoxScoreSlots, parseInningHeader } from './liveTextPage.js'

const BATTER_LINE = /^([1-9])번타자\s+([^\s:]+)$/
const BATTER_CHANGE = /^([1-9])번타자\s+([^\s:]+)\s*:\s*(?:대타|대주자)\s+([^\s:]+)\s*\(으\)로 교체$/
const RUNNER_CHANGE = /^[123]루주자\s+([^\s:]+)\s*:\s*대주자\s+([^\s:]+)\s*\(으\)로 교체$/
const RESULT_LINE = /^([^\s:]+)\s*:\s*(\S.*)$/

/**
 * Names the batting-order slots seen since the current half-inning began. Every runner on base batted in it.
 * A slot becomes null as soon as a line about its player cannot be understood.
 */
function battersThisHalf(lines: readonly string[]): Map<number, string | null> {
  const slots = new Map<number, string | null>()
  let atBat: number | null = null

  for (const line of lines) {
    const batter = BATTER_LINE.exec(line)
    if (batter?.[1] && batter[2]) {
      atBat = Number(batter[1])
      slots.set(atBat, batter[2])
      continue
    }

    const batterChange = BATTER_CHANGE.exec(line)
    if (batterChange?.[1] && batterChange[2] && batterChange[3]) {
      const order = Number(batterChange[1])
      const known = slots.get(order)
      slots.set(order, known === undefined || known === batterChange[2] ? batterChange[3] : null)
      continue
    }

    const runnerChange = RUNNER_CHANGE.exec(line)
    if (runnerChange?.[1] && runnerChange[2]) {
      const matches = [...slots].filter(([, name]) => name === runnerChange[1])
      for (const [order] of matches) {
        slots.set(order, matches.length === 1 ? runnerChange[2] : null)
      }
      if (matches.length === 0) {
        // Someone on base was replaced, but we cannot tell whom.
        slots.clear()
      }
      continue
    }

    if (/교체|변경/.test(line)) {
      for (const [order, name] of slots) {
        if (name !== null && line.includes(name)) {
          slots.set(order, null)
        }
      }
      continue
    }

    const result = RESULT_LINE.exec(line)
    if (atBat !== null && result?.[1] && result[2] && parseBattedBall(result[2], null).contact !== null) {
      if (slots.get(atBat) !== result[1]) {
        slots.set(atBat, null)
      }
      atBat = null
    }
  }

  return slots
}

/** Adds names to the runners KBO reports by batting order. A name the box score contradicts stays null. */
export function nameRunners(html: string, game: NormalizedGame): BaseRunners | null {
  if (!game.runners || !game.inning) {
    return game.runners ?? null
  }

  const lines = chronologicalLines(html)
  const headerIndex = lines.map((line) => parseInningHeader(line) !== null).lastIndexOf(true)
  const header = parseInningHeader(lines[headerIndex] ?? '')
  const isCurrent = header?.inning === game.inning.number && header.half === game.inning.half
  const slots = isCurrent ? battersThisHalf(lines.slice(headerIndex + 1)) : new Map<number, string | null>()
  const battingTeam = game.inning.half === 'top' ? game.awayTeam : game.homeTeam
  const boxScore = parseBoxScoreSlots(html, battingTeam.name)
  const nameOf = (battingOrder: number): string | null => {
    const fromText = slots.get(battingOrder) ?? null
    const listed = boxScore?.find((slot) => slot.battingOrder === battingOrder)?.name
    return listed === undefined || listed === fromText ? fromText : null
  }
  const named = (runner: BaseRunner | null) => runner && {
    ...runner,
    name: nameOf(runner.battingOrder)
  }

  return {
    first: named(game.runners.first),
    second: named(game.runners.second),
    third: named(game.runners.third)
  }
}
