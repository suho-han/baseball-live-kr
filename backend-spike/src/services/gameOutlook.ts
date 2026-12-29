import { findHeadToHead } from './headToHead.js'
import { withAnd, withSubject, withTopic } from '../utils/koreanParticle.js'
import type { HeadToHeadBySeason } from './headToHead.js'
import type { GameAnalysis, NormalizedGame, ProbablePitcherSummary, TeamRecordSummary } from '../models/normalizedGame.js'

/** Below this, rank and win-loss say little about a team. */
const MIN_TEAM_GAMES = 10
/** Decisions stand in for starts, which the pitcher summary does not carry. */
const MIN_PITCHER_DECISIONS = 3
/** With fewer current-season sentences than this, last season's record is added. */
const MIN_CURRENT_SENTENCES = 2
const REGULAR_SEASON_GAMES = 144
const MIN_STREAK = 2
const DAY_MS = 86_400_000

interface OutlookOptions {
  readonly headToHead?: HeadToHeadBySeason
}

function gamesPlayed(record: TeamRecordSummary): number {
  return record.wins + record.losses + record.draws
}

/**
 * The KBO standings page can still show the finished season before a new one
 * starts. A team cannot have played more games than days since March 1.
 */
function usableRecord(record: TeamRecordSummary | null | undefined, date: string): TeamRecordSummary | null {
  if (!record || gamesPlayed(record) < MIN_TEAM_GAMES) {
    return null
  }

  const year = Number(date.slice(0, 4))
  const day = Date.UTC(year, Number(date.slice(4, 6)) - 1, Number(date.slice(6, 8)))
  return gamesPlayed(record) <= (day - Date.UTC(year, 2, 1)) / DAY_MS ? record : null
}

function winLossText(record: { wins: number, losses: number, draws: number }): string {
  return `${record.wins}승 ${record.losses}패${record.draws > 0 ? ` ${record.draws}무` : ''}`
}

function streakText(streak: string | null): string | null {
  const match = /^(\d+)(승|패)$/.exec(streak?.trim() ?? '')
  return match && Number(match[1]) >= MIN_STREAK ? `${match[1]}연${match[2]}` : null
}

function teamSentence(name: string, record: TeamRecordSummary | null): string | null {
  if (!record) {
    return null
  }

  const standing = `${winLossText(record)}${record.rank == null ? '' : `, ${record.rank}위`}`
  if (gamesPlayed(record) >= REGULAR_SEASON_GAMES) {
    return `${withTopic(name)} 정규시즌을 ${standing}로 마쳤습니다.`
  }

  const streak = streakText(record.streak)
  return `${withTopic(name)} ${standing}입니다.${streak ? ` 최근 ${streak} 중입니다.` : ''}`
}

function hasEnoughDecisions(pitcher: ProbablePitcherSummary): boolean {
  return (pitcher.record?.wins ?? 0) + (pitcher.record?.losses ?? 0) >= MIN_PITCHER_DECISIONS
}

function starterSentence(game: NormalizedGame): string | null {
  const { away, home } = game.probablePitchers
  const awayEra = away.name ? away.record?.era ?? null : null
  const homeEra = home.name ? home.record?.era ?? null : null

  if (awayEra != null && homeEra != null) {
    const values = `선발 평균자책점은 ${away.name} ${awayEra.toFixed(2)}, ${home.name} ${homeEra.toFixed(2)}입니다.`
    if (awayEra === homeEra || !hasEnoughDecisions(away) || !hasEnoughDecisions(home)) {
      return values
    }

    const better = awayEra < homeEra ? game.awayTeam.name : game.homeTeam.name
    return `${values} 선발 기록은 ${withSubject(better)} 앞섭니다.`
  }

  if (awayEra != null) {
    return `${game.awayTeam.name} 선발 ${withTopic(away.name ?? '')} 평균자책점 ${awayEra.toFixed(2)}입니다.`
  }

  if (homeEra != null) {
    return `${game.homeTeam.name} 선발 ${withTopic(home.name ?? '')} 평균자책점 ${homeEra.toFixed(2)}입니다.`
  }

  return null
}

function rankSentence(
  game: NormalizedGame,
  away: TeamRecordSummary | null,
  home: TeamRecordSummary | null
): string | null {
  if (away?.rank == null || home?.rank == null || Math.abs(away.rank - home.rank) > 1) {
    return null
  }

  return `${away.rank}위 ${withAnd(game.awayTeam.name)} ${home.rank}위 ${game.homeTeam.name}의 맞대결입니다.`
}

function headToHeadSentence(game: NormalizedGame, bySeason?: HeadToHeadBySeason): string | null {
  const season = Number(game.date.slice(0, 4)) - 1
  const record = findHeadToHead(season, game.awayTeam.id, game.homeTeam.id, bySeason)
  if (!record) {
    return null
  }

  if (record.wins === record.losses) {
    return `지난해 정규시즌 상대전적은 ${winLossText(record)}로 같았습니다.`
  }

  const awayLed = record.wins > record.losses
  const leader = awayLed ? game.awayTeam.name : game.homeTeam.name
  const fromLeader = awayLed ? record : { ...record, wins: record.losses, losses: record.wins }
  return `지난해 정규시즌 상대전적은 ${withSubject(leader)} ${winLossText(fromLeader)}로 앞섰습니다.`
}

/**
 * Writes the pregame outlook from recorded values only. Returns null when there
 * is nothing to base a sentence on, and for games that are not upcoming.
 */
export function buildGameOutlook(game: NormalizedGame, options: OutlookOptions = {}): GameAnalysis | null {
  if (game.status !== 'scheduled') {
    return null
  }

  const away = usableRecord(game.teamRecords?.away, game.date)
  const home = usableRecord(game.teamRecords?.home, game.date)
  const awaySummary = teamSentence(game.awayTeam.name, away)
  const homeSummary = teamSentence(game.homeTeam.name, home)
  const keyPoints = [starterSentence(game), rankSentence(game, away, home)]
    .filter((sentence): sentence is string => sentence !== null)

  const basis: NonNullable<GameAnalysis['basis']> = []
  const currentCount = keyPoints.length + (awaySummary ? 1 : 0) + (homeSummary ? 1 : 0)
  if (currentCount > 0) {
    basis.push('currentSeason')
  }

  if (currentCount < MIN_CURRENT_SENTENCES) {
    const previous = headToHeadSentence(game, options.headToHead)
    if (previous) {
      keyPoints.push(previous)
      basis.push('previousSeason')
    }
  }

  return basis.length === 0 ? null : { awaySummary, homeSummary, keyPoints, origin: 'rule', basis }
}

/** Always recomputed, so a stored snapshot never keeps an outdated outlook. */
export function attachGameOutlook(game: NormalizedGame): NormalizedGame {
  return { ...game, analysis: buildGameOutlook(game) }
}
