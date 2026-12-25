import { HEAD_TO_HEAD_BY_SEASON } from '../data/headToHeadRecords.js'
import type { HeadToHeadRecord, SeasonHeadToHead } from '../data/headToHeadRecords.js'

export type HeadToHeadBySeason = Readonly<Record<number, SeasonHeadToHead>>

/** Returns the pairing seen from `teamId`, whichever way round it was entered. */
export function findHeadToHead(
  season: number,
  teamId: string,
  opponentId: string,
  bySeason: HeadToHeadBySeason = HEAD_TO_HEAD_BY_SEASON
): HeadToHeadRecord | null {
  for (const record of bySeason[season]?.records ?? []) {
    if (record.teamId === teamId && record.opponentId === opponentId) {
      return record
    }

    if (record.teamId === opponentId && record.opponentId === teamId) {
      return { teamId, opponentId, wins: record.losses, losses: record.wins, draws: record.draws }
    }
  }

  return null
}

/** Lists entry mistakes: each pair must appear once and add up to `gamesPerPair`. */
export function headToHeadProblems(
  season: SeasonHeadToHead,
  teamIds: readonly string[],
  gamesPerPair = 16
): string[] {
  const problems: string[] = []
  const seen = new Map<string, number>()
  const known = new Set(teamIds)

  for (const { teamId, opponentId, wins, losses, draws } of season.records) {
    const pair = [teamId, opponentId].sort().join('-')
    seen.set(pair, (seen.get(pair) ?? 0) + 1)

    if (!known.has(teamId) || !known.has(opponentId) || teamId === opponentId) {
      problems.push(`${pair}: unknown pairing`)
    }

    if (wins + losses + draws !== gamesPerPair) {
      problems.push(`${pair}: ${wins + losses + draws} games, expected ${gamesPerPair}`)
    }
  }

  for (const [index, teamId] of teamIds.entries()) {
    for (const opponentId of teamIds.slice(index + 1)) {
      const pair = [teamId, opponentId].sort().join('-')
      const count = seen.get(pair) ?? 0
      if (count !== 1) {
        problems.push(`${pair}: entered ${count} times`)
      }
    }
  }

  return problems
}
