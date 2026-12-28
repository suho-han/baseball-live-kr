import type { NormalizedGame } from '../models/normalizedGame.js'

export function makeTestLiveGame(date: string, fetchedAt = new Date().toISOString()): NormalizedGame {
  const year = date.slice(0, 4)
  const month = date.slice(4, 6)
  const day = date.slice(6, 8)

  return {
    gameId: `${date}LTHH0`,
    date,
    venue: '대전',
    startTime: `${year}-${month}-${day}T18:30:00.000+09:00`,
    broadcastChannels: ['TEST'],
    homepageLinks: {
      gameCenter: null,
      preview: null,
      review: null,
      highlight: null
    },
    pitcherDecisions: {
      win: null,
      loss: null,
      save: null
    },
    status: 'live',
    starterStatus: 'ready',
    awayTeam: {
      id: 'LT',
      name: '롯데'
    },
    homeTeam: {
      id: 'HH',
      name: '한화'
    },
    score: {
      away: 12,
      home: 9
    },
    inning: {
      number: 7,
      half: 'bottom'
    },
    count: {
      balls: 2,
      strikes: 1,
      outs: 1
    },
    bases: {
      first: true,
      second: true,
      third: false
    },
    runners: {
      first: {
        battingOrder: 3,
        name: '문현빈'
      },
      second: {
        battingOrder: 2,
        name: '손아섭'
      },
      third: null
    },
    defense: {
      teamId: 'LT',
      pitcher: '김원중',
      catcher: '유강남',
      first: '나승엽',
      second: null,
      third: '손호영',
      short: '이호준',
      left: '레이예스',
      center: '황성빈',
      right: '윤동희'
    },
    lineups: {
      away: {
        batters: [
          { battingOrder: 1, position: '8', name: '황성빈', atBats: 5, hits: 2 },
          { battingOrder: 2, position: '9', name: '윤동희', atBats: 4, hits: 2 },
          { battingOrder: 3, position: '7', name: '레이예스', atBats: 5, hits: 3 },
          { battingOrder: 4, position: 'D', name: '전준우', atBats: 4, hits: 1 },
          { battingOrder: 5, position: '3', name: '나승엽', atBats: 4, hits: 2 },
          { battingOrder: 6, position: '5', name: '손호영', atBats: 4, hits: 1 },
          { battingOrder: 7, position: '4', name: '고승민', atBats: 3, hits: 1 },
          { battingOrder: 8, position: '2', name: '유강남', atBats: 3, hits: 1 },
          { battingOrder: 9, position: '6', name: '이호준', atBats: 4, hits: 1 }
        ],
        pitcher: { name: '김원중', pitches: 18, strikeouts: 2 }
      },
      home: {
        batters: [
          { battingOrder: 1, position: '9', name: '페라자', atBats: 4, hits: 1 },
          { battingOrder: 2, position: '7', name: '손아섭', atBats: 4, hits: 2 },
          { battingOrder: 3, position: '8', name: '문현빈', atBats: 4, hits: 2 },
          { battingOrder: 4, position: '5', name: '노시환', atBats: 3, hits: 1, results: ['유격수 땅볼 아웃', '볼넷', '중견수 앞 1루타', '삼진 아웃'] },
          { battingOrder: 5, position: '3', name: '채은성', atBats: 3, hits: 2 },
          { battingOrder: 6, position: 'D', name: '강백호', atBats: 3, hits: 1 },
          { battingOrder: 7, position: '4', name: '하주석', atBats: 3, hits: 1 },
          { battingOrder: 8, position: '2', name: '최재훈', atBats: 2, hits: 0 },
          { battingOrder: 9, position: '6', name: '심우준', atBats: 3, hits: 1 }
        ],
        pitcher: { name: '김서현', pitches: 11, strikeouts: 1 }
      }
    },
    current: {
      batter: '노시환',
      pitcher: '김원중'
    },
    probablePitchers: {
      away: {
        name: '반즈',
        record: null
      },
      home: {
        name: '문동주',
        record: null
      }
    },
    recentPlay: '7회말 한화 공격, 1사 1,2루에서 노시환 타석',
    playLog: {
      source: 'kbo-official',
      plays: [
        {
          id: '7-bottom-atBat-문현빈-1',
          kind: 'atBat',
          inning: 7,
          half: 'bottom',
          batter: '문현빈',
          result: '볼넷',
          detail: null,
          runners: [
            {
              name: '손아섭',
              fromBase: 1,
              text: '2루까지 진루',
              scored: false
            }
          ],
          isScoring: false,
          contact: 'none',
          battedBall: null
        },
        {
          id: '7-bottom-atBat-손아섭-1',
          kind: 'atBat',
          inning: 7,
          half: 'bottom',
          batter: '손아섭',
          result: '중견수 앞 1루타',
          detail: null,
          runners: [],
          isScoring: false,
          contact: 'batted',
          battedBall: {
            zone: 'center',
            kind: 'single',
            isBunt: false,
            isFoul: false,
            isDoublePlay: false,
            distanceMeters: null
          }
        },
        {
          id: '7-top-substitution-투수 정우주 → 투수 김서현-1',
          kind: 'substitution',
          inning: 7,
          half: 'top',
          batter: null,
          result: '투수 정우주 → 투수 김서현',
          detail: null,
          runners: [],
          isScoring: false,
          contact: null,
          battedBall: null
        },
        {
          id: '7-top-atBat-레이예스-1',
          kind: 'atBat',
          inning: 7,
          half: 'top',
          batter: '레이예스',
          result: '유격수 땅볼 아웃',
          detail: '유격수->1루수 송구아웃',
          runners: [],
          isScoring: false,
          contact: 'batted',
          battedBall: {
            zone: 'short',
            kind: 'groundBall',
            isBunt: false,
            isFoul: false,
            isDoublePlay: false,
            distanceMeters: null
          }
        }
      ]
    },
    teamRecords: {
      away: {
        wins: 32,
        losses: 35,
        draws: 1,
        rank: 8,
        streak: '1승'
      },
      home: {
        wins: 38,
        losses: 29,
        draws: 1,
        rank: 3,
        streak: '2승'
      }
    },
    boxScore: {
      away: {
        runs: 12,
        hits: 14,
        errors: 1,
        walks: 5
      },
      home: {
        runs: 9,
        hits: 11,
        errors: 0,
        walks: 4
      },
      linescore: [
        { inning: 1, away: 2, home: 0 },
        { inning: 2, away: 0, home: 3 },
        { inning: 3, away: 4, home: 1 },
        { inning: 4, away: 1, home: 0 },
        { inning: 5, away: 3, home: 2 },
        { inning: 6, away: 2, home: 1 },
        { inning: 7, away: 0, home: null }
      ]
    },
    lineupPreview: {
      away: ['윤동희', '고승민', '레이예스'],
      home: ['문현빈', '페라자', '노시환']
    },
    analysis: {
      awaySummary: '롯데는 두 자리 득점 이후 불펜 운영이 관건입니다.',
      homeSummary: '한화는 장타 한 방이면 추격 흐름을 이어갈 수 있습니다.',
      keyPoints: ['두 자리 점수 표시 검증', '1사 1,2루', '7회말 진행 중']
    },
    sourceMeta: {
      rawStatusCode: 'TEST_LIVE',
      rawTopBottomCode: 'B',
      fetchedAt
    }
  }
}
