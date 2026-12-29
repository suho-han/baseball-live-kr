import type { PlayLog } from './playLog.js'

export interface NormalizedGame {
  gameId: string
  date: string
  venue: string | null
  /** Added when a response is sent, never stored in a snapshot. Null in a dome or when it is unknown. */
  weather?: GameWeather | null
  startTime: string | null
  broadcastChannels: string[]
  homepageLinks: {
    gameCenter: string | null
    preview: string | null
    review: string | null
    highlight: string | null
  }
  pitcherDecisions: {
    win: string | null
    loss: string | null
    save: string | null
  }
  status: 'scheduled' | 'live' | 'final' | 'delayed' | 'cancelled' | 'unknown'
  starterStatus: StarterStatus
  awayTeam: {
    id: string
    name: string
  }
  homeTeam: {
    id: string
    name: string
  }
  score: {
    away: number
    home: number
  }
  inning: {
    number: number
    half: 'top' | 'bottom'
  } | null
  count: {
    balls: number
    strikes: number
    outs: number
  } | null
  bases: {
    first: boolean
    second: boolean
    third: boolean
  } | null
  /** Live games only. */
  runners?: BaseRunners | null
  /** Team in the field. Live games only. */
  defense?: Defense | null
  /** Current batting orders from the box score. Live games only. */
  lineups?: Lineups | null
  current: {
    batter: string | null
    pitcher: string | null
    batterId?: string | null
    pitcherId?: string | null
    /** This batter against this pitcher. Null until one of their plate appearances is stored. */
    matchup?: MatchupRecord | null
  } | null
  probablePitchers: {
    away: ProbablePitcherSummary
    home: ProbablePitcherSummary
  }
  recentPlay: string | null
  /** Absent when no play source was read, e.g. before or after a game. */
  playLog?: PlayLog | null
  teamRecords: {
    away: TeamRecordSummary | null
    home: TeamRecordSummary | null
  } | null
  boxScore: {
    away: TeamBoxScore
    home: TeamBoxScore
    linescore: Array<{
      inning: number
      away: number | null
      home: number | null
    }>
  } | null
  lineupPreview: {
    away: string[]
    home: string[]
  } | null
  analysis: GameAnalysis | null
  sourceMeta: {
    rawStatusCode: string | null
    rawTopBottomCode: string | null
    fetchedAt: string
  }
}

export interface GameAnalysis {
  awaySummary: string | null
  homeSummary: string | null
  keyPoints: string[]
  /** How the text was made. `rule` is our own template text, not an official KBO article. */
  origin?: 'rule'
  /** Which season's records the text rests on. */
  basis?: Array<'currentSeason' | 'previousSeason'>
}

export interface MatchupRecord {
  /** Show this next to the average: most pairs have only a few. */
  plateAppearances: number
  atBats: number
  hits: number
  doubles: number
  triples: number
  homeRuns: number
  walks: number
  hitByPitch: number
  strikeouts: number
  avg: number | null
  games: number
  /** First and last game counted (YYYYMMDD). Only imported games count, so this is not a career record. */
  from: string
  to: string
  /** Newest first. */
  recent: MatchupPlateAppearance[]
}

export interface MatchupPlateAppearance {
  date: string
  inning: number
  half: 'top' | 'bottom'
  text: string
}

export type StarterStatus = 'ready' | 'missing' | 'notDue'

export interface ProbablePitcherSummary {
  name: string | null
  record: PitcherSeasonSummary | null
}

export interface PitcherSeasonSummary {
  wins: number | null
  losses: number | null
  era: number | null
  whip: number | null
}

export interface TeamRecordSummary {
  wins: number
  losses: number
  draws: number
  rank: number | null
  streak: string | null
}

export interface TeamBoxScore {
  runs: number
  hits: number | null
  errors: number | null
  walks: number | null
}

/** Keys match `BattedBallZone`. Null when the position's holder is not certain. */
export interface Defense {
  /** Team in the field; matches `awayTeam.id` or `homeTeam.id`. */
  teamId: string
  pitcher: string | null
  catcher: string | null
  first: string | null
  second: string | null
  third: string | null
  short: string | null
  left: string | null
  center: string | null
  right: string | null
}

export interface LineupSlot {
  battingOrder: number
  /** KBO position code: 1-9 are fielding positions, D is the designated hitter, H is a pinch hitter. */
  position: string
  name: string
  /** Today's at-bats and hits. */
  atBats: number | null
  hits: number | null
  /** Today's results, first plate appearance first. Null when they don't match the at-bats. */
  results?: string[] | null
}

export interface LineupPitcher {
  name: string
  /** Thrown today. */
  pitches: number | null
  strikeouts: number | null
}

export interface TeamLineup {
  batters: LineupSlot[]
  pitcher: LineupPitcher | null
}

/** A team is null when its table is missing or incomplete. */
export interface Lineups {
  away: TeamLineup | null
  home: TeamLineup | null
}

export interface BaseRunner {
  battingOrder: number
  /** Null unless the live text proves who holds this batting-order slot now. */
  name: string | null
}

export interface BaseRunners {
  first: BaseRunner | null
  second: BaseRunner | null
  third: BaseRunner | null
}

export type WeatherCondition = 'clear' | 'partlyCloudy' | 'cloudy' | 'rain' | 'snow'

export type Daylight = 'day' | 'sunset' | 'night'

export interface GameWeather {
  /** Ballpark key shared with the ballpark drawings. */
  ballpark: string
  condition: WeatherCondition
  daylight: Daylight
  /** Time the condition is valid for, ISO 8601 in UTC. */
  observedAt: string
  /** The licence requires this credit, with its link, wherever the weather is shown. */
  attribution: {
    text: string
    url: string
  }
}
