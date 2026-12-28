import type { Play } from '../models/playLog.js'
import { parseBattedBall } from './battedBallMapper.js'
import { chronologicalLines, parseInningHeader } from './liveTextPage.js'
import type { InningHalf } from './liveTextPage.js'

export const MAX_PLAYS_PER_GAME = 30

const BATTER_LINE = /^[0-9]+번타자\s+([^\s:]+)$/
const RUNNER_LINE = /^([123])(?:루)?주자\s+([^:]+?)\s*:\s*(.+)$/
const SUBSTITUTION_LINE = /^([^:]+?)\s*:\s*(.+?)\s*\(으\)로 교체$/
const POSITION_CHANGE_LINE = /^([^:]+?)\s*:\s*([^\s:(]+)\(으\)로 수비위치 변경$/
const RESULT_LINE = /^([가-힣A-Za-z0-9.·-]{1,25})\s*:\s*(\S.*)$/
const NON_BATTER_LABEL = /^(?:승리투수|패전투수|무승부투수|세이브(?:투수)?|홀드(?:투수)?|주심|심판)$/
const SCORING_TEXT = /홈인|홈런/

export type PlayDraft = Omit<Play, 'id'>

function splitDetail(text: string): Pick<Play, 'result' | 'detail'> {
  const match = /^(.+?)\s*\(([^()]+)\)$/.exec(text)
  return match?.[1] && match[2]
    ? { result: match[1], detail: match[2] }
    : { result: text, detail: null }
}

function withStableIds(plays: readonly PlayDraft[]): Play[] {
  const occurrences = new Map<string, number>()
  return plays.map((play) => {
    const inning = play.inning === null ? 'unknown' : `${play.inning}-${play.half}`
    // Other kinds have no batter, so their text identifies them.
    const key = `${inning}-${play.kind}-${play.batter ?? play.result}`
    const occurrence = (occurrences.get(key) ?? 0) + 1
    occurrences.set(key, occurrence)
    return { id: `${key}-${occurrence}`, ...play }
  })
}

/** Groups KBO LiveText lines into at-bats and substitutions, newest first. */
export function parseKboPlays(html: string): Play[] {
  return withStableIds(parsePlayDrafts(html)).reverse().slice(0, MAX_PLAYS_PER_GAME)
}

/** Every play of the game, oldest first. */
export function parsePlayDrafts(html: string): PlayDraft[] {
  const plays: PlayDraft[] = []
  let section: InningHalf | null = null
  let atBat: PlayDraft | null = null
  let previousLine: string | null = null

  for (const line of chronologicalLines(html)) {
    if (line === previousLine) {
      continue
    }
    previousLine = line

    const header = parseInningHeader(line)
    if (header) {
      section = header
      atBat = null
      continue
    }

    if (BATTER_LINE.test(line)) {
      atBat = null
      continue
    }

    const position = { inning: section?.inning ?? null, half: section?.half ?? null }
    const substitution = SUBSTITUTION_LINE.exec(line) ?? POSITION_CHANGE_LINE.exec(line)
    if (substitution?.[1] && substitution[2]) {
      plays.push({
        kind: 'substitution',
        ...position,
        batter: null,
        result: `${substitution[1]} → ${substitution[2]}`,
        detail: null,
        runners: [],
        isScoring: false,
        contact: null,
        battedBall: null
      })
      continue
    }

    const runner = RUNNER_LINE.exec(line)
    if (runner?.[2] && runner[3]) {
      const scored = runner[3].includes('홈인')
      const move = { name: runner[2], fromBase: Number(runner[1]), text: runner[3], scored }
      if (atBat) {
        atBat.runners.push(move)
        atBat.isScoring ||= scored
      } else {
        // A steal or wild pitch during the next at-bat, before it has a result.
        plays.push({
          kind: 'baserunning',
          ...position,
          batter: null,
          result: `${runner[1]}루주자 ${runner[2]} ${runner[3]}`,
          detail: null,
          runners: [move],
          isScoring: scored,
          contact: null,
          battedBall: null
        })
      }
      continue
    }

    const result = RESULT_LINE.exec(line)
    if (result?.[1] && result[2] && !NON_BATTER_LABEL.test(result[1])) {
      const sentence = splitDetail(result[2])
      atBat = {
        kind: 'atBat',
        ...position,
        batter: result[1],
        ...sentence,
        runners: [],
        isScoring: SCORING_TEXT.test(result[2]),
        ...parseBattedBall(sentence.result, sentence.detail)
      }
      plays.push(atBat)
    }
  }

  return plays
}
