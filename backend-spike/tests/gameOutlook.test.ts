import { describe, expect, it } from 'vitest'

import { HEAD_TO_HEAD_BY_SEASON } from '../src/data/headToHeadRecords.js'
import { mapScheduledGame } from '../src/mappers/gameMapper.js'
import { buildGameOutlook } from '../src/services/gameOutlook.js'
import { findHeadToHead, headToHeadProblems } from '../src/services/headToHead.js'
import type { NormalizedGame, PitcherSeasonSummary, TeamRecordSummary } from '../src/models/normalizedGame.js'

const TEAM_IDS = ['LG', 'KT', 'SS', 'HT', 'OB', 'HH', 'NC', 'SK', 'WO', 'LT']

function team(wins: number, losses: number, draws: number, rank: number, streak: string | null): TeamRecordSummary {
  return { wins, losses, draws, rank, streak }
}

function pitcher(wins: number, losses: number, era: number): PitcherSeasonSummary {
  return { wins, losses, era, whip: null }
}

function game(overrides: Partial<NormalizedGame> = {}): NormalizedGame {
  return {
    ...mapScheduledGame({
      gameId: '20260714WOHH0',
      date: '20260714',
      awayTeam: { id: 'WO', name: '키움' },
      homeTeam: { id: 'HH', name: '한화' },
      startTime: null,
      venue: null,
      broadcastChannels: [],
      note: null,
      links: { gameCenter: null, preview: null, review: null, highlight: null },
      statusHint: null
    }),
    ...overrides
  }
}

const teamRecords = { away: team(29, 57, 1, 10, '4패'), home: team(40, 40, 2, 6, '1승') }
const starters = (away: PitcherSeasonSummary | null, home: PitcherSeasonSummary | null) => ({
  away: { name: '로젠버그', record: away },
  home: { name: '왕옌청', record: home }
})
// Made-up numbers: they only exercise the sentence shapes.
const headToHead = {
  2025: { source: 'test', records: [{ teamId: 'HH', opponentId: 'WO', wins: 10, losses: 5, draws: 1 }] }
}

describe('buildGameOutlook', () => {
  it('writes sentences from current-season records', () => {
    expect(buildGameOutlook(game({
      teamRecords,
      probablePitchers: starters(pitcher(5, 3, 2.87), pitcher(6, 4, 3.41))
    }), { headToHead })).toEqual({
      awaySummary: '키움은 29승 57패 1무, 10위입니다. 최근 4연패 중입니다.',
      homeSummary: '한화는 40승 40패 2무, 6위입니다.',
      keyPoints: ['선발 평균자책점은 로젠버그 2.87, 왕옌청 3.41입니다. 선발 기록은 키움이 앞섭니다.'],
      origin: 'rule',
      basis: ['currentSeason']
    })
  })

  it('does not pick a better starter from few decisions or equal records', () => {
    for (const [away, home] of [
      [pitcher(1, 0, 0), pitcher(6, 4, 3.41)],
      [pitcher(5, 3, 3.41), pitcher(6, 4, 3.41)]
    ]) {
      const points = buildGameOutlook(game({ probablePitchers: starters(away, home) }))?.keyPoints ?? []
      expect(points[0]).toContain('선발 평균자책점은')
      expect(points[0]).not.toContain('앞섭니다')
    }
  })

  it('falls back to last season when there are too few games', () => {
    expect(buildGameOutlook(game({
      date: '20260401',
      teamRecords: { away: team(2, 1, 0, 1, '2승'), home: team(1, 2, 0, 7, '1패') }
    }), { headToHead })).toEqual({
      awaySummary: null,
      homeSummary: null,
      keyPoints: ['지난해 정규시즌 상대전적은 한화가 10승 5패 1무로 앞섰습니다.'],
      origin: 'rule',
      basis: ['previousSeason']
    })
  })

  it('adds last season when only one current-season sentence is available', () => {
    const outlook = buildGameOutlook(game({ probablePitchers: starters(pitcher(5, 3, 2.87), null) }), { headToHead })
    expect(outlook?.keyPoints).toEqual([
      '키움 선발 로젠버그는 평균자책점 2.87입니다.',
      '지난해 정규시즌 상대전적은 한화가 10승 5패 1무로 앞섰습니다.'
    ])
    expect(outlook?.basis).toEqual(['currentSeason', 'previousSeason'])
  })

  it('ignores last season standings still shown early in a new season', () => {
    expect(buildGameOutlook(game({
      date: '20260401',
      teamRecords: { away: team(50, 90, 4, 10, '1승'), home: team(57, 83, 4, 9, '2패') }
    }))).toBeNull()
  })

  it('drops the regular-season streak once the season is over', () => {
    const outlook = buildGameOutlook(game({
      date: '20261020',
      teamRecords: { away: team(83, 58, 3, 2, '4패'), home: team(90, 49, 5, 1, '10승') }
    }))
    expect(outlook?.awaySummary).toBe('키움은 정규시즌을 83승 58패 3무, 2위로 마쳤습니다.')
    expect(outlook?.keyPoints).toEqual(['2위 키움과 1위 한화의 맞대결입니다.'])
  })

  it('stays empty without records and for games that are not upcoming', () => {
    expect(buildGameOutlook(game(), { headToHead: {} })).toBeNull()
    for (const status of ['live', 'final', 'cancelled', 'delayed'] as const) {
      expect(buildGameOutlook(game({ status, teamRecords }), { headToHead })).toBeNull()
    }
  })
})

describe('head-to-head records', () => {
  it('reads a pairing from either side', () => {
    expect(findHeadToHead(2025, 'WO', 'HH', headToHead)).toMatchObject({ wins: 5, losses: 10, draws: 1 })
    expect(findHeadToHead(2025, 'WO', 'LG', headToHead)).toBeNull()
  })

  it('reports missing pairs and wrong totals', () => {
    const problems = headToHeadProblems({
      source: 'test',
      records: [{ teamId: 'LG', opponentId: 'KT', wins: 9, losses: 6, draws: 0 }]
    }, ['LG', 'KT', 'SS'])
    expect(problems).toEqual([
      'KT-LG: 15 games, expected 16',
      'LG-SS: entered 0 times',
      'KT-SS: entered 0 times'
    ])
  })

  it('uses the committed 2026 record for 2027 games', () => {
    expect(buildGameOutlook(game({ date: '20270403' }))?.keyPoints).toEqual([
      '지난해 정규시즌 상대전적은 키움이 10승 5패 1무로 앞섰습니다.'
    ])
  })

  it('has no entry mistakes in the committed seasons', () => {
    for (const season of Object.values(HEAD_TO_HEAD_BY_SEASON)) {
      expect(headToHeadProblems(season, TEAM_IDS)).toEqual([])
    }
  })
})
