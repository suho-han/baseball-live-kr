import { describe, expect, it } from 'vitest'

import { makeTestLiveGame } from '../src/fixtures/testLiveGame.js'
import { mapLineups } from '../src/mappers/lineupMapper.js'
import { mapLiveBoxScore } from '../src/mappers/liveBoxScoreMapper.js'

// Table and sentence shapes follow a finished game page read on 2026-12-28. The names and numbers are samples.
const BATTING = ['타자', '타수', '득점', '안타', '홈런', '타점', '도루', '희타', '볼넷', '삼진', '병살', '실책']
const PITCHING = ['투수', '이닝', '타자', '투구', '타수', '안타', '홈런', '희타', '볼넷', '삼진', '실점', '자책']

function table(caption: string, columns: string[], rows: Array<Array<string | number>>) {
  const head = columns.map((column) => `<th scope="col">${column}</th>`).join('')
  const body = rows.map((row) => `<tr>${row.map((cell) => `<td>${cell}</td>`).join('')}</tr>`).join('\n')
  return `<table><caption>${caption}</caption><thead><tr>${head}</tr></thead><tbody>${body}</tbody></table>`
}

const batters = (hits: number, walks: number, errors: number) => Array.from({ length: 9 }, (_, index) => (
  [`선수${index}`, 3, 0, index === 0 ? hits : 0, 0, 0, 0, 0, index === 1 ? walks : 0, 0, 0, index === 2 ? errors : 0]
))

const TABLES = table('롯데 ', BATTING, batters(4, 2, 0))
  + table('롯데 라인업', PITCHING, [['반즈', '3.0', 14, 52, 12, 5, 0, 0, 1, 3, 2, 2], ['김원중', '0.1', 3, 11, 2, 1, 0, 0, 0, 1, 1, 1]])
  + table('한화 라인업', BATTING, batters(6, 1, 1))
  + table('한화 라인업', PITCHING, [['문동주', '4.0', 16, 61, 14, 4, 1, 0, 2, 5, 3, 3]])

/** KBO lists each half-inning newest first, with its header last. */
const block = (inning: number, ...halves: string[][]) => (
  `<div id="numCont${inning}">${halves.map((lines) => [...lines].reverse().join('<br />')).reverse().join('<br />')}</div>`
)

const PAGE = TABLES
  + block(1, ['1회초 롯데 공격', '1번타자 윤동희', '윤동희 : 삼진 아웃'], ['1회말 한화 공격', '1번타자 이원석', '이원석 : 몸에 맞는 볼'])
  + block(2, ['2회초 롯데 공격', '4번타자 전준우', '전준우 : 좌익수 뒤 홈런 (홈런거리:110M)', '1루주자 나승엽 : 홈인'],
    ['2회말 한화 공격', '5번타자 채은성', '채은성 : 우익수 앞 1루타', '3루주자 노시환 : 홈인'])
  + block(3, ['3회초 롯데 공격', '1번타자 윤동희', '윤동희 : 삼진 아웃'],
    ['3회말 한화 공격', '3루주자 문현빈 : 폭투로 홈인', '6번타자 하주석', '하주석 : 볼넷'])

const game = (inning: number, half: 'top' | 'bottom', away: number, home: number) => ({
  ...makeTestLiveGame('20260615'), inning: { number: inning, half }, score: { away, home }
})

describe('mapLiveBoxScore', () => {
  it('counts runs per inning and adds up the team totals', () => {
    expect(mapLiveBoxScore(PAGE, game(3, 'bottom', 2, 2))).toEqual({
      away: { runs: 2, hits: 4, errors: 0, walks: 2 },
      home: { runs: 2, hits: 6, errors: 1, walks: 2 },
      linescore: [
        { inning: 1, away: 0, home: 0 },
        { inning: 2, away: 2, home: 1 },
        { inning: 3, away: 0, home: 1 }
      ]
    })
  })

  it('leaves the current half-inning empty while the page trails the official score', () => {
    expect(mapLiveBoxScore(PAGE, game(3, 'bottom', 2, 3))?.linescore.at(-1)).toEqual({ inning: 3, away: 0, home: null })
  })

  it('gives no linescore when a run is missing and the page has not reached the current half-inning', () => {
    // The page ends in the third inning, so the run may have scored there or later.
    expect(mapLiveBoxScore(PAGE, game(4, 'top', 3, 2))?.linescore).toEqual([])
  })

  it('leaves the bottom half empty until it is played', () => {
    const top = PAGE.replace(/<br \/>3회말[\s\S]*$|하주석[\s\S]*?3회말 한화 공격<br \/>/, '')
    expect(mapLiveBoxScore(top, game(3, 'top', 2, 1))?.linescore.at(-1)).toEqual({ inning: 3, away: 0, home: null })
  })

  it('gives no linescore when the count cannot be right', () => {
    expect(mapLiveBoxScore(PAGE, game(3, 'bottom', 3, 2))?.linescore).toEqual([])
    expect(mapLiveBoxScore(PAGE, game(3, 'bottom', 2, 1))?.linescore).toEqual([])
    expect(mapLiveBoxScore('', game(3, 'bottom', 2, 2))).toMatchObject({ away: { hits: null, walks: null }, linescore: [] })
  })
})

it('adds pitch counts and today\'s hits to the lineups', () => {
  const rows = Array.from({ length: 9 }, (_, index) => (
    `<tr><th scope="row">${index + 1}</th><td>${index + 1}</td><td>선수${index}</td><td>3</td><td>0</td><td>${index}</td><td>0</td></tr>`
  )).join('')
  const slots = `<table><caption>롯데 타자</caption>${rows}</table>`
    + '<table><caption>롯데 투수</caption><tr><th scope="row">P</th><td>김원중</td></tr></table>'
  const lineups = mapLineups(slots + TABLES, game(3, 'bottom', 2, 2))
  expect(lineups?.away?.batters[2]).toEqual({ battingOrder: 3, position: '3', name: '선수2', atBats: 3, hits: 2, results: null })
  expect(lineups?.away?.pitcher).toEqual({ name: '김원중', pitches: 11, strikeouts: 1 })
})

it('lists a batter\'s results from the whole game, only when they match the at-bats', () => {
  const rows = (atBats: number) => Array.from({ length: 9 }, (_, index) => (
    `<tr><th scope="row">${index + 1}</th><td>8</td><td>${index === 0 ? '윤동희' : `선수${index}`}</td><td>${index === 0 ? atBats : 0}</td><td>0</td><td>1</td><td>0</td></tr>`
  )).join('')
  const innings = Array.from({ length: 5 }, (_, index) => block(
    index + 1,
    [`${index + 1}회초 롯데 공격`, '1번타자 윤동희', index === 1 ? '윤동희 : 볼넷' : '윤동희 : 삼진 아웃',
      ...Array.from({ length: 9 }, (__, out) => `대타${out} : 유격수 땅볼 아웃`)]
  )).join('')
  const page = (atBats: number) => `<table><caption>롯데 타자</caption>${rows(atBats)}</table>${innings}`
  const first = (atBats: number) => mapLineups(page(atBats), game(5, 'top', 0, 0))?.away?.batters[0]?.results

  // Fifty plays, more than the play log keeps.
  expect(first(4)).toEqual(['삼진 아웃', '볼넷', '삼진 아웃', '삼진 아웃', '삼진 아웃'])
  expect(first(5)).toBeNull()
})
