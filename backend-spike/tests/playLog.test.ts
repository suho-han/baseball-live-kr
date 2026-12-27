import { describe, expect, it, vi } from 'vitest'

import { openDatabase } from '../src/db/database.js'
import { makeTestLiveGame } from '../src/fixtures/testLiveGame.js'
import { parsePreviousAtBatResult } from '../src/mappers/liveTextMapper.js'
import { MAX_PLAYS_PER_GAME, parseKboPlays } from '../src/mappers/playLogMapper.js'
import type { Play } from '../src/models/playLog.js'
import { listLatestGameSnapshots, upsertGameSnapshots } from '../src/repositories/gameSnapshotRepository.js'
import { loadPlays } from '../src/services/playSources.js'
import type { PlaySource } from '../src/services/playSources.js'

const html = (lines: string[]) => lines
  .map((line) => `<span class="normaiflTxt"> ${line.replace(/>/g, '&gt;')}<br /></span>`)
  .join('\n')

// Wording and order follow the KBO live text page of a finished 2026 game.
const NEWEST_FIRST = [
  '6번타자 김선빈',
  '1루주자 최형우 : 2루까지 진루',
  '3루주자 나성범 : 홈인',
  '윤도현 : 좌익수 앞 1루타',
  '5번타자 카스트로 : 대타 윤도현 (으)로 교체',
  '투수 박시후 : 투수 서진용 (으)로 교체',
  '5번타자 카스트로',
  '8회말 KIA 공격',
  '---------------------------------------',
  '에레디아 : 1루수 땅볼 아웃 (1루수 태그아웃)',
  '0-1 2out',
  '5번타자 에레디아',
  '김재환 : 1루수 땅볼 아웃 (1루수->투수 1루 터치아웃)',
  '4번타자 김재환',
  '8회초 SSG 공격'
]

describe('parseKboPlays', () => {
  it('groups newest-first sections by inning and at-bat', () => {
    const plays = parseKboPlays(html(NEWEST_FIRST))

    expect(plays.map((play) => [play.inning, play.half, play.kind, play.batter, play.result])).toEqual([
      [8, 'bottom', 'atBat', '윤도현', '좌익수 앞 1루타'],
      [8, 'bottom', 'substitution', null, '5번타자 카스트로 → 대타 윤도현'],
      [8, 'bottom', 'substitution', null, '투수 박시후 → 투수 서진용'],
      [8, 'top', 'atBat', '에레디아', '1루수 땅볼 아웃'],
      [8, 'top', 'atBat', '김재환', '1루수 땅볼 아웃']
    ])
    expect(plays[0]).toMatchObject({
      isScoring: true,
      runners: [
        { name: '나성범', fromBase: 3, text: '홈인', scored: true },
        { name: '최형우', fromBase: 1, text: '2루까지 진루', scored: false }
      ]
    })
    expect(plays[4]?.detail).toBe('1루수->투수 1루 터치아웃')
  })

  it('orders innings by header, since the page lists inning 1 first and the newest line first inside it', () => {
    const page = [
      ['김재환 : 삼진 아웃', '4번타자 김재환', '1회말 두산 공격', '홍창기 : 볼넷', '1번타자 홍창기', '1회초 LG 공격'],
      ['7회말 4번타순 5구 후 20:56 ~ 20:56 KT요청 비디오 판독: 양의지 1루 포스아웃 관련 세이프→아웃',
        '문보경 : 좌익수 플라이 아웃', '5번타자 문보경', '2회초 LG 공격'],
      []
    ].map((lines, index) => `<div id="numCont${index + 1}" class="numCon">${html(lines)}</div>`).join('')

    expect(parseKboPlays(`<td>승리투수: 고영표</td>${page}`).map((play) => [play.inning, play.half, play.batter])).toEqual([
      [2, 'top', '문보경'], [1, 'bottom', '김재환'], [1, 'top', '홍창기']
    ])
    expect(parsePreviousAtBatResult(page)).toBe('문보경 : 좌익수 플라이 아웃')
  })

  it('keeps steals and mid-at-bat runs, and position changes', () => {
    const plays = parseKboPlays(html([
      '중견수 최원준 : 우익수(으)로 수비위치 변경', '3루주자 최원준 : 홈인', '1루주자 김현수 : 도루로 2루까지 진루',
      '3번타자 안현민', '3회초 KT 공격'
    ]))
    expect(plays.map((play) => [play.kind, play.result, play.isScoring])).toEqual([
      ['substitution', '중견수 최원준 → 우익수', false],
      ['baserunning', '3루주자 최원준 홈인', true],
      ['baserunning', '1루주자 김현수 도루로 2루까지 진루', false]
    ])
  })

  it('keeps existing ids when new plays arrive and drops repeated lines', () => {
    const before = parseKboPlays(html(NEWEST_FIRST))
    const after = parseKboPlays(html(['김선빈 : 삼진 아웃', '김선빈 : 삼진 아웃', ...NEWEST_FIRST]))

    expect(after).toHaveLength(before.length + 1)
    expect(after.slice(1)).toEqual(before)
    expect(new Set(after.map((play) => play.id)).size).toBe(after.length)
  })

  it('caps the list and ignores text without plays', () => {
    const many = Array.from({ length: 40 }, (_, index) => `타자${index} : 볼넷`)
    const plays = parseKboPlays(html(many))
    expect(plays).toHaveLength(MAX_PLAYS_PER_GAME)
    expect(plays[0]).toMatchObject({ batter: '타자39', inning: null, half: null })
    expect(parseKboPlays('')).toEqual([])
    expect(parseKboPlays(html(['3회말 두산 공격', '0-1 2out', '승리투수 : 양현종', '무승부투수:유토 박상원']))).toEqual([])
  })
})

it('does not report a pitching change as the previous at-bat result', () => {
  expect(parsePreviousAtBatResult(html(['투수 박시후 : 투수 서진용 (으)로 교체', ...NEWEST_FIRST.slice(3)])))
    .toBe('윤도현 : 좌익수 앞 1루타')
})

describe('loadPlays', () => {
  const game = makeTestLiveGame('20260615') // 7회말
  const play = (inning: number): Play => ({
    id: `p${inning}`, kind: 'atBat', inning, half: 'bottom', batter: '노시환',
    result: '볼넷', detail: null, runners: [], isScoring: false
  })
  const source = (fetchPlays: PlaySource['fetchPlays']): PlaySource => ({ id: 'kbo-official', fetchPlays })
  const returning = (label: string, plays: Play[]) => source(async () => ({ recentPlay: label, plays }))
  const failing = source(async () => { throw new Error('down') })

  it('does not call later sources when the first one is current', async () => {
    const second = vi.fn()
    const loaded = await loadPlays(game, '20260615', [returning('first', [play(7)]), source(second)])
    expect(loaded?.recentPlay).toBe('first')
    expect(second).not.toHaveBeenCalled()
  })

  it.each([
    ['failed', failing],
    ['empty', returning('empty', [])],
    ['stale', returning('stale', [play(5)])]
  ])('falls through when the first source is %s', async (_, first) => {
    const loaded = await loadPlays(game, '20260615', [first, returning('second', [play(7)])])
    expect(loaded).toMatchObject({ recentPlay: 'second', plays: [{ id: 'p7' }] })
  })

  it('prefers stale plays over none and returns null only when all fail', async () => {
    const loaded = await loadPlays(game, '20260615', [returning('empty', []), returning('stale', [play(5)]), failing])
    expect(loaded?.recentPlay).toBe('stale')
    expect(await loadPlays(game, '20260615', [failing, failing])).toBeNull()
  })
})

it('restores the play log from a stored snapshot', () => {
  vi.stubEnv('BASEBALL_LIVE_KR_DB_ENABLED', '1')
  const db = openDatabase(':memory:')
  const game = makeTestLiveGame('20260615')
  upsertGameSnapshots('20260615', [game], db)
  expect(listLatestGameSnapshots('20260615', db)).toEqual([game])
  db.close()
  vi.unstubAllEnvs()
})
