/** One regular-season pairing, seen from `teamId`. */
export interface HeadToHeadRecord {
  readonly teamId: string
  readonly opponentId: string
  readonly wins: number
  readonly losses: number
  readonly draws: number
}

export interface SeasonHeadToHead {
  /** Where the numbers were read, e.g. page name and the date they were copied. */
  readonly source: string
  readonly records: readonly HeadToHeadRecord[]
}

/**
 * Final regular-season head-to-head records by season, entered once by hand.
 * Finished seasons do not change, so nothing here is collected automatically.
 * Without a season's entry the outlook leaves the head-to-head sentence out.
 */
export const HEAD_TO_HEAD_BY_SEASON: Readonly<Record<number, SeasonHeadToHead>> = {
  2026: {
    source: 'KBO 기록실 팀 순위 페이지 "팀간승패표", 2026 정규시즌, 2026-12-25 확인',
    records: [
      { teamId: 'SS', opponentId: 'KT', wins: 9, losses: 7, draws: 0 },
      { teamId: 'SS', opponentId: 'HT', wins: 7, losses: 9, draws: 0 },
      { teamId: 'SS', opponentId: 'LG', wins: 8, losses: 8, draws: 0 },
      { teamId: 'SS', opponentId: 'OB', wins: 7, losses: 8, draws: 1 },
      { teamId: 'SS', opponentId: 'SK', wins: 9, losses: 7, draws: 0 },
      { teamId: 'SS', opponentId: 'LT', wins: 8, losses: 8, draws: 0 },
      { teamId: 'SS', opponentId: 'NC', wins: 12, losses: 4, draws: 0 },
      { teamId: 'SS', opponentId: 'HH', wins: 12, losses: 3, draws: 1 },
      { teamId: 'SS', opponentId: 'WO', wins: 11, losses: 4, draws: 1 },
      { teamId: 'KT', opponentId: 'HT', wins: 10, losses: 6, draws: 0 },
      { teamId: 'KT', opponentId: 'LG', wins: 10, losses: 6, draws: 0 },
      { teamId: 'KT', opponentId: 'OB', wins: 11, losses: 4, draws: 1 },
      { teamId: 'KT', opponentId: 'SK', wins: 8, losses: 7, draws: 1 },
      { teamId: 'KT', opponentId: 'LT', wins: 10, losses: 5, draws: 1 },
      { teamId: 'KT', opponentId: 'NC', wins: 11, losses: 5, draws: 0 },
      { teamId: 'KT', opponentId: 'HH', wins: 12, losses: 3, draws: 1 },
      { teamId: 'KT', opponentId: 'WO', wins: 11, losses: 4, draws: 1 },
      { teamId: 'HT', opponentId: 'LG', wins: 9, losses: 7, draws: 0 },
      { teamId: 'HT', opponentId: 'OB', wins: 7, losses: 9, draws: 0 },
      { teamId: 'HT', opponentId: 'SK', wins: 11, losses: 4, draws: 1 },
      { teamId: 'HT', opponentId: 'LT', wins: 10, losses: 5, draws: 1 },
      { teamId: 'HT', opponentId: 'NC', wins: 5, losses: 11, draws: 0 },
      { teamId: 'HT', opponentId: 'HH', wins: 10, losses: 6, draws: 0 },
      { teamId: 'HT', opponentId: 'WO', wins: 12, losses: 4, draws: 0 },
      { teamId: 'LG', opponentId: 'OB', wins: 11, losses: 4, draws: 1 },
      { teamId: 'LG', opponentId: 'SK', wins: 9, losses: 7, draws: 0 },
      { teamId: 'LG', opponentId: 'LT', wins: 9, losses: 7, draws: 0 },
      { teamId: 'LG', opponentId: 'NC', wins: 10, losses: 6, draws: 0 },
      { teamId: 'LG', opponentId: 'HH', wins: 8, losses: 8, draws: 0 },
      { teamId: 'LG', opponentId: 'WO', wins: 10, losses: 6, draws: 0 },
      { teamId: 'OB', opponentId: 'SK', wins: 8, losses: 8, draws: 0 },
      { teamId: 'OB', opponentId: 'LT', wins: 10, losses: 6, draws: 0 },
      { teamId: 'OB', opponentId: 'NC', wins: 12, losses: 4, draws: 0 },
      { teamId: 'OB', opponentId: 'HH', wins: 7, losses: 8, draws: 1 },
      { teamId: 'OB', opponentId: 'WO', wins: 11, losses: 4, draws: 1 },
      { teamId: 'SK', opponentId: 'LT', wins: 8, losses: 7, draws: 1 },
      { teamId: 'SK', opponentId: 'NC', wins: 10, losses: 4, draws: 2 },
      { teamId: 'SK', opponentId: 'HH', wins: 6, losses: 10, draws: 0 },
      { teamId: 'SK', opponentId: 'WO', wins: 8, losses: 8, draws: 0 },
      { teamId: 'LT', opponentId: 'NC', wins: 7, losses: 9, draws: 0 },
      { teamId: 'LT', opponentId: 'HH', wins: 5, losses: 11, draws: 0 },
      { teamId: 'LT', opponentId: 'WO', wins: 14, losses: 2, draws: 0 },
      { teamId: 'NC', opponentId: 'HH', wins: 13, losses: 3, draws: 0 },
      { teamId: 'NC', opponentId: 'WO', wins: 8, losses: 8, draws: 0 },
      { teamId: 'HH', opponentId: 'WO', wins: 5, losses: 10, draws: 1 }
    ]
  }
}
