export type PlaySourceId = 'kbo-official'

export type PlayHalf = 'top' | 'bottom'

/** Outfield direction, or the infielder the sentence names. */
export type BattedBallZone =
  | 'left' | 'leftCenter' | 'center' | 'rightCenter' | 'right'
  | 'pitcher' | 'catcher' | 'first' | 'second' | 'short' | 'third'

export type BattedBallKind =
  | 'groundBall' | 'flyBall' | 'lineDrive'
  | 'infieldHit' | 'single' | 'double' | 'triple' | 'homeRun'

/** `none` is a strikeout, walk, or hit by pitch. */
export type PlayContact = 'batted' | 'none'

export interface BattedBall {
  zone: BattedBallZone | null
  kind: BattedBallKind | null
  isBunt: boolean
  isFoul: boolean
  isDoublePlay: boolean
  /** Home runs only, and only when the sentence states it. */
  distanceMeters: number | null
}

export interface PlayRunner {
  name: string
  fromBase: number | null
  text: string
  scored: boolean
}

export interface Play {
  id: string
  /** `baserunning` is a steal or advance between results. */
  kind: 'atBat' | 'substitution' | 'baserunning'
  inning: number | null
  half: PlayHalf | null
  batter: string | null
  /** Short sentence without the parenthesised fielding detail. */
  result: string
  detail: string | null
  runners: PlayRunner[]
  isScoring: boolean
  /** Null when the sentence could not be read; absent in snapshots stored before this field. */
  contact?: PlayContact | null
  battedBall?: BattedBall | null
}

export interface PlayLog {
  source: PlaySourceId
  /** Newest first. */
  plays: Play[]
}
