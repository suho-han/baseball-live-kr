import { describe, expect, it } from 'vitest'

import { makeTestLiveGame } from '../src/fixtures/testLiveGame.js'
import { mapRunners } from '../src/mappers/baseMapper.js'
import { mapDefense } from '../src/mappers/defenseMapper.js'
import { mapLineups } from '../src/mappers/lineupMapper.js'
import { nameRunners } from '../src/mappers/runnerMapper.js'

const on = (battingOrder: number) => ({ battingOrder, name: null })

// 7회말 한화 공격: order 2 on second, order 3 on first.
const game = { ...makeTestLiveGame('20260615'), runners: { first: on(3), second: on(2), third: null } }
const BASE = ['7회초 롯데 공격', '3번타자 레이예스', '레이예스 : 볼넷', '7회말 한화 공격',
  '2번타자 손아섭', '손아섭 : 중견수 앞 1루타', '3번타자 문현빈', '문현빈 : 볼넷', '4번타자 노시환']

function names(lines: string[], target = game) {
  // KBO sends each half-inning newest first, with its header last.
  const runners = nameRunners([...lines].reverse().join('<br />'), target)
  return [runners?.first?.name, runners?.second?.name, runners?.third?.name]
}

describe('nameRunners', () => {
  it('names runners by batting order from the current half-inning only', () => {
    expect(names(BASE)).toEqual(['문현빈', '손아섭', undefined])
  })

  it('follows pinch hitters and pinch runners', () => {
    expect(names([...BASE, '2루주자 손아섭 : 대주자 이원석 (으)로 교체'])).toEqual(['문현빈', '이원석', undefined])
    expect(names([...BASE.slice(0, 7), '3번타자 문현빈 : 대타 이진영 (으)로 교체', '이진영 : 볼넷']))
      .toEqual(['이진영', '손아섭', undefined])
  })

  it('leaves a runner unnamed when a change about that player is not understood', () => {
    expect(names([...BASE, '손아섭 : 이원석 교체'])).toEqual(['문현빈', null, undefined])
    expect(names([...BASE.slice(0, 7), '이진영 : 볼넷'])).toEqual([null, '손아섭', undefined])
  })

  it('names nobody when a replaced runner is unknown', () => {
    expect(names([...BASE, '2루주자 채은성 : 대주자 이원석 (으)로 교체'])).toEqual([null, null, undefined])
  })

  it('names nobody when the text is for another half-inning or empty', () => {
    expect(names(BASE.slice(0, 3))).toEqual([null, null, undefined])
    expect(names([])).toEqual([null, null, undefined])
  })
})

function boxScore(team: string, rows: Array<[string, string]>, pitcher: string) {
  const body = rows.map(([position, name], index) => (
    `<tr><th scope="row">${index + 1}</th>\n<td${index % 2 ? '' : ' class="position"'}>${position}</td>\n<td>${name}</td><td>0</td></tr>`
  )).join('')
  return `<table><caption>${team} 타자</caption>${body}</table>`
    + `<table><caption>${team} 투수</caption><tr><th scope="row">P</th><td colspan="2" class="position">${pitcher}</td></tr></table>`
}

const LOTTE: Array<[string, string]> = [
  ['9', '윤동희'], ['4', '고승민'], ['7', '레이예스'], ['D', '전준우'], ['3', '나승엽'],
  ['5', '손호영'], ['6', '이호준'], ['2', '유강남'], ['8', '황성빈']
]

const HALF_7_BOTTOM = '<div id="numCont7">7회말 한화 공격<br /></div>'

describe('mapDefense', () => {
  it('lists the fielding team from the box score', () => {
    expect(mapDefense(boxScore('롯데', LOTTE, '김원중') + HALF_7_BOTTOM, game)).toEqual({
      teamId: 'LT', pitcher: '김원중', catcher: '유강남', first: '나승엽', second: '고승민', third: '손호영',
      short: '이호준', left: '레이예스', center: '황성빈', right: '윤동희'
    })
  })

  it('leaves a position empty when nobody or two players hold it, or the pitcher is unconfirmed', () => {
    const changed = LOTTE.map(([position, name]): [string, string] => (
      name === '고승민' ? ['H', '노진혁'] : name === '황성빈' ? ['7', name] : [position, name]
    ))
    expect(mapDefense(boxScore('롯데', changed, '정철원') + HALF_7_BOTTOM, game)).toMatchObject({
      pitcher: null, second: null, left: null, center: null, first: '나승엽'
    })
  })

  it('switches teams with the half-inning and returns nothing while the two responses disagree', () => {
    const hanwha = LOTTE.map(([position], index): [string, string] => [position, `한화${index + 1}`])
    const boxes = boxScore('롯데', LOTTE, '김원중') + boxScore('한화', hanwha, '김서현')
    const nextHalf = { ...game, inning: { number: 8, half: 'top' as const }, current: { batter: null, pitcher: '김서현' } }

    expect(mapDefense(boxes + HALF_7_BOTTOM, nextHalf)).toBeNull()
    const page = `${boxes}${HALF_7_BOTTOM}<div id="numCont8">8회초 롯데 공격<br /></div>`
    expect(mapDefense(page, game)).toBeNull()
    expect(mapDefense(page, nextHalf)).toMatchObject({ teamId: 'HH', pitcher: '김서현', catcher: '한화8' })
  })

  it('returns nothing for another team or an incomplete table', () => {
    expect(mapDefense(boxScore('한화', LOTTE, '김원중') + HALF_7_BOTTOM, game)).toBeNull()
    expect(mapDefense(boxScore('롯데', LOTTE.slice(1), '김원중') + HALF_7_BOTTOM, game)).toBeNull()
  })
})

describe('mapLineups', () => {
  it('lists both batting orders with the pitchers', () => {
    const hanwha = LOTTE.map(([position], index): [string, string] => [position, `한화${index + 1}`])
    const lineups = mapLineups(boxScore('롯데', LOTTE, '김원중') + boxScore('한화', hanwha, '김서현'), game)
    expect(lineups?.away?.batters).toHaveLength(9)
    expect(lineups?.away?.batters[3]).toEqual({ battingOrder: 4, position: 'D', name: '전준우', atBats: null, hits: null, results: null })
    expect(lineups?.away?.pitcher).toEqual({ name: '김원중', pitches: null, strikeouts: null })
    expect(lineups?.home?.batters[0]?.name).toBe('한화1')
    expect(lineups?.home?.pitcher?.name).toBe('김서현')
  })

  it('leaves out a team whose table is incomplete, and returns null without any table', () => {
    const page = boxScore('롯데', LOTTE, '김원중') + boxScore('한화', LOTTE.slice(1), '김서현')
    expect(mapLineups(page, game)).toMatchObject({ away: { pitcher: { name: '김원중' } }, home: null })
    expect(mapLineups('', game)).toBeNull()
  })
})

it('drops a runner name that the box score contradicts', () => {
  const rows = LOTTE.map(([position], index): [string, string] => [position, ['정은원', '손아섭', '이진영'][index] ?? `선수${index}`])
  const page = `${boxScore('한화', rows, '김서현')}<div id="numCont7">${[...BASE].reverse().join('<br />')}</div>`
  const runners = nameRunners(page, game)
  expect([runners?.first?.name, runners?.second?.name]).toEqual([null, '손아섭'])
})

it('reads batting orders from the official base fields', () => {
  expect(mapRunners({ G_ID: 'x', B1_BAT_ORDER_NO: 4, B2_BAT_ORDER_NO: '0', B3_BAT_ORDER_NO: '9' }))
    .toEqual({ first: on(4), second: null, third: on(9) })
})
