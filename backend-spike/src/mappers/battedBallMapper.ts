import type { BattedBall, BattedBallKind, BattedBallZone, PlayContact } from '../models/playLog.js'

const NO_CONTACT = /삼진|낫\s*아웃|볼넷|고의\s*4구|고의사구|사구|몸에 맞는|타격방해/
const OTHER_CONTACT = /번트|병살|실책|야수선택/

// KBO sentences open with the place, e.g. "좌중간 2루타" or "유격수 땅볼 아웃".
const ZONES: ReadonlyArray<readonly [RegExp, BattedBallZone]> = [
  [/^좌중[간월]/, 'leftCenter'],
  [/^우중[간월]/, 'rightCenter'],
  [/^(?:좌익수|좌전|좌월)/, 'left'],
  [/^(?:중견수|중전|중월)/, 'center'],
  [/^(?:우익수|우전|우월)/, 'right'],
  [/^투수/, 'pitcher'],
  [/^포수/, 'catcher'],
  [/^1루수/, 'first'],
  [/^2루수/, 'second'],
  [/^유격수/, 'short'],
  [/^3루수/, 'third']
]

const KINDS: ReadonlyArray<readonly [RegExp, BattedBallKind]> = [
  [/홈런/, 'homeRun'],
  [/3루타/, 'triple'],
  [/2루타/, 'double'],
  [/내야\s*안타/, 'infieldHit'],
  [/1루타|안타/, 'single'],
  [/땅볼/, 'groundBall'],
  [/플라이|뜬공/, 'flyBall'],
  [/라인드라이브|직선타/, 'lineDrive']
]

function firstMatch<T>(table: ReadonlyArray<readonly [RegExp, T]>, text: string): T | null {
  return table.find(([pattern]) => pattern.test(text))?.[1] ?? null
}

/** Reads only what the sentence states. Anything it leaves out stays null. */
export function parseBattedBall(
  result: string,
  detail: string | null
): { contact: PlayContact | null, battedBall: BattedBall | null } {
  if (NO_CONTACT.test(result)) {
    return { contact: 'none', battedBall: null }
  }

  const kind = firstMatch(KINDS, result)
  if (kind === null && !OTHER_CONTACT.test(result)) {
    return { contact: null, battedBall: null }
  }

  const distance = kind === 'homeRun'
    ? /거리\s*:?\s*([0-9]{2,3})\s*(?:m|미터)/i.exec(`${result} ${detail ?? ''}`)?.[1]
    : undefined

  return {
    contact: 'batted',
    battedBall: {
      zone: firstMatch(ZONES, result),
      kind,
      isBunt: /번트/.test(result),
      isFoul: /파울/.test(result),
      isDoublePlay: /병살/.test(result),
      distanceMeters: distance === undefined ? null : Number(distance)
    }
  }
}
