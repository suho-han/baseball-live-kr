import { execFileSync } from 'node:child_process'
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

vi.mock('../src/clients/kboClient.js', () => ({
  fetchKboGameDate: vi.fn(),
  fetchKboGameList: vi.fn(),
  fetchKboLiveTextView: vi.fn(),
  fetchKboScheduleList: vi.fn(),
  fetchKboTeamRankDailyPage: vi.fn()
}))

import { openDatabase } from '../src/db/database.js'
import { classifyOutcome, parsePlateAppearances } from '../src/mappers/plateAppearanceMapper.js'
import { getMatchupRecord, savePlateAppearances } from '../src/repositories/plateAppearanceRepository.js'
import { getTodayGames } from '../src/services/gameService.js'
import { decodeSavedPage, readSavedLiveTextPage } from '../src/services/savedLiveTextPage.js'
import {
  cleanupGameServiceTestState, mockGameList, resetGameServiceTestState, seedPitcherRecord, TEST_DATE, TEST_INPUT_DATE
} from './gameServiceTestSupport.js'
import type { DatabaseSync } from 'node:sqlite'

// Sample sentences in the wording and order of finished games. The importer was checked against the box score of
// the real page of 20260616HHNC0 on 2026-12-27; that page is not stored here.
const GAME_ID = '20260601LGHT0'
const FIRST = ['1회초 LG 공격', '1번타자 홍창기', '홍창기 : 중견수 앞 1루타', '2번타자 신민재', '1루주자 홍창기 : 2루까지 진루', '신민재 : 볼넷']
const FIRST_BOTTOM = ['1회말 KIA 공격', '1번타자 김도영', '김도영 : 좌월 홈런 (홈런거리:120M)']
const SECOND = ['2회초 LG 공격', '1번타자 홍창기', '투수 양현종 : 투수 전상현 (으)로 교체', '홍창기 : 삼진 아웃']
const END = ['승리투수: 양현종', '경기종료']
const TEAMS = { away: 'LG', home: 'KIA' }

/** Like the real page: innings ascend, and each inning block lists its newest line first. */
function blocks(oldestFirst: string[]): string {
  const byInning = new Map<string, string[]>()
  let inning = '1'
  for (const line of oldestFirst) {
    inning = /^([0-9]+)회[초말] .*공격$/.exec(line)?.[1] ?? inning
    byInning.set(inning, [line, ...byInning.get(inning) ?? []])
  }
  const pitcher = (team: string, name: string) =>
    `<table><caption>${team} 투수</caption><tr><th scope="row">P</th><td>${name}</td></tr></table>`
  return [...byInning].map(([number, lines]) => `<div id="numCont${number}">${
    lines.map((line) => `<span class="normaiflTxt"> ${line.replace(/>/g, '&gt;')}<br></span>`).join('\n')
  }</div>`).join('') + pitcher('LG', '임찬규') + pitcher('KIA', '전상현')
}

function savedPage(lines: string[], gameId = GAME_ID, seriesId = '0'): string {
  const url = `https://www.koreabaseball.com/Game/LiveText.aspx?leagueId=1&amp;seriesId=${seriesId}&amp;gameId=${gameId}&amp;gyear=2026`
  return `<!DOCTYPE html>\n<!-- saved from url=(0099)${url} -->\n<html><body><a href="?gameId=20260601NCKT0">NC</a>${blocks(lines)}</body></html>`
}

const parse = (...lines: string[][]) => parsePlateAppearances(blocks(lines.flat()), TEAMS).appearances

describe('classifyOutcome', () => {
  it.each([
    ['우중간 2루타', 'double'],
    ['3루수 내야안타', 'single'],
    ['3루수 번트안타', 'single'],
    ['2루수 땅볼 아웃 (2루수->1루수 송구아웃)', 'out'],
    ['유격수 병살타 아웃', 'out'],
    ['유격수 실책으로 출루', 'out'],
    ['중견수 희생플라이 아웃', 'sacrifice'],
    ['투수 희생번트 아웃 (투수->1루수 송구아웃)', 'sacrifice'],
    ['스트라이크 낫아웃', 'strikeout'],
    ['포수 스트라이크 낫 아웃 (포수 태그아웃)', 'strikeout'],
    ['유격수 앞 땅볼로 출루', 'out'],
    ['자동 고의4구', 'walk'],
    ['몸에 맞는 볼', 'hitByPitch'],
    ['비디오 판독', 'unknown']
  ])('reads %s as %s', (text, outcome) => {
    expect(classifyOutcome(text)).toBe(outcome)
  })
})

describe('parsePlateAppearances', () => {
  it('pairs each batter with the pitcher on the mound, also for a team that never changed pitchers', () => {
    expect(parse(FIRST, FIRST_BOTTOM, SECOND, END).map((item) => [
      item.inning, item.half, item.sequence, item.batter, item.pitcher, item.outcome
    ])).toEqual([
      [1, 'top', 1, '홍창기', '양현종', 'single'],
      [1, 'top', 2, '신민재', '양현종', 'walk'],
      [1, 'bottom', 1, '김도영', '임찬규', 'homeRun'],
      [2, 'top', 1, '홍창기', '전상현', 'strikeout']
    ])
  })

  it('does not count the pitchers named after the last out', () => {
    const items = parse(FIRST, ['승리투수: 양현종', '패전투수: 임찬규', '세이브투수: 전상현', '무승부투수:양현종 임찬규'])
    expect(items.map((item) => item.batter)).toEqual(['홍창기', '신민재'])
  })

  it('keeps one appearance when the same line repeats or the call is corrected', () => {
    expect(parse(FIRST.slice(0, 3), ['홍창기 : 중견수 플라이 아웃'])).toMatchObject([{ batter: '홍창기', outcome: 'out' }])
  })

  it('does not guess a pitcher when half-innings or a pitching change are missing', () => {
    expect(parse(FIRST, ['3회초 LG 공격', '홍창기 : 볼넷']).map((item) => item.pitcher)).toEqual([null, null, null])
    expect(parse(SECOND, ['3회초 LG 공격', '문보경 : 볼넷', '투수 최지민 : 투수 정해영 (으)로 교체', '박동원 : 볼넷'])
      .map((item) => item.pitcher)).toEqual([null, null, '정해영'])
  })

  it('does not carry a pitching change across a missing inning', () => {
    const fourth = ['4회초 LG 공격', '문보경 : 볼넷']
    const change = (from: string, to: string) => `투수 ${from} : 투수 ${to} (으)로 교체`
    const pitchers = (...lines: string[][]) => parse(...lines).map((item) => item.pitcher)

    expect(pitchers(SECOND, fourth)).toEqual(['전상현', null])
    expect(pitchers(SECOND, ['3회초 LG 공격', '박동원 : 볼넷'], fourth)).toEqual(['전상현', '전상현', '전상현'])
    expect(pitchers(FIRST, ['3회초 LG 공격', change('전상현', '정해영'), '문보경 : 볼넷'])).toEqual([null, null, '정해영'])
    // The next change names the same pitcher, so nobody else pitched in between.
    expect(pitchers(SECOND, fourth, [change('전상현', '정해영')])).toEqual(['전상현', '전상현'])
  })

  it('uses the box score pitcher only when the text reaches the end of the game', () => {
    expect(parse(FIRST).map((item) => item.pitcher)).toEqual([null, null])
    expect(parse(FIRST, END).map((item) => item.pitcher)).toEqual(['전상현', '전상현'])
  })

  it('does not take a review notice for an inning header or a steal for a result', () => {
    const items = parse(FIRST, [
      '1루주자 신민재 : 도루로 2루까지 진루',
      '1회초 3번타순 5구 후 20:56 ~ 20:56 KT요청 비디오 판독: 문보경 1루 포스아웃 관련 세이프→아웃',
      '문보경 : 삼진 아웃'
    ])
    expect(items.map((item) => [item.sequence, item.batter])).toEqual([[1, '홍창기'], [2, '신민재'], [3, '문보경']])
  })
})

describe('readSavedLiveTextPage', () => {
  it('takes the game from the saved address, not from links to other games', () => {
    const { game, page } = readSavedLiveTextPage(savedPage([...FIRST, ...FIRST_BOTTOM]), '문자중계.html')
    expect(game).toEqual({ gameId: GAME_ID, date: '20260601', awayTeamId: 'LG', homeTeamId: 'HT' })
    expect(page.appearances).toHaveLength(3)
  })

  it('reads the game from the page script when the browser did not save the address', () => {
    const page = (seriesId: string) =>
      `<script>var seriesId = "${seriesId}"; var gameId = "${GAME_ID}";</script><a href="?gameId=20260601NCKT0">NC</a>${blocks(FIRST)}`
    expect(readSavedLiveTextPage(page('0'), '1.html').game.gameId).toBe(GAME_ID)
    expect(() => readSavedLiveTextPage(page('1'), '1.html')).toThrow('정규시즌')
  })

  it('falls back to the file name or a given id', () => {
    expect(readSavedLiveTextPage(blocks(FIRST), `/tmp/${GAME_ID}.html`).game.gameId).toBe(GAME_ID)
    expect(readSavedLiveTextPage(blocks(FIRST), 'a.html', GAME_ID).game.gameId).toBe(GAME_ID)
    expect(() => readSavedLiveTextPage(blocks(FIRST), 'a.html')).toThrow('어느 경기인지')
  })

  it('refuses pages that would put wrong numbers in the record', () => {
    expect(() => readSavedLiveTextPage('<html>로그인</html>', `${GAME_ID}.html`)).toThrow('문자중계 내용이 없어요')
    expect(() => readSavedLiveTextPage(savedPage(FIRST, '20260601NCHT0'), 'a.html')).toThrow('팀')
    expect(() => readSavedLiveTextPage(savedPage(FIRST, GAME_ID, '1'), 'a.html')).toThrow('정규시즌')
  })

  it('reads a page saved in the older Korean encoding', () => {
    expect(decodeSavedPage(Uint8Array.from([0xb0, 0xa1]))).toBe('가')
    expect(decodeSavedPage(new TextEncoder().encode('가'))).toBe('가')
  })
})

describe('matchup record', () => {
  let db: DatabaseSync
  const batter = { name: '홍창기', teamId: 'LG', playerId: '1' }
  const pitcher = { name: '양현종', teamId: 'HT', playerId: '2' }
  const save = (gameId: string, ...lines: string[][]) => {
    const { game, page } = readSavedLiveTextPage(savedPage(lines.flat(), gameId), 'a.html')
    savePlateAppearances(game, page, 'kbo-saved-page', db)
  }
  const addToRoster = (id: string, name: string, teamId: string, season: number) => {
    db.prepare("insert or ignore into teams values (?, ?, ?, ?, null, null, '', '')").run(teamId, teamId, teamId, teamId)
    db.prepare("insert or ignore into players values (?, ?, ?, null, null, null, '', '')").run(id, name, name)
    db.prepare("insert into player_team_seasons values (?, ?, ?, null, null, '', '')").run(id, teamId, season)
  }

  beforeEach(() => { db = openDatabase(':memory:') })
  afterEach(() => db.close())

  it('does not count again when the same or a corrected page is imported', () => {
    save(GAME_ID, FIRST, FIRST_BOTTOM, SECOND)
    save(GAME_ID, FIRST, FIRST_BOTTOM, SECOND)
    expect(getMatchupRecord(batter, pitcher, '20260601', db)).toEqual({
      plateAppearances: 1, atBats: 1, hits: 1, doubles: 0, triples: 0, homeRuns: 0,
      walks: 0, hitByPitch: 0, strikeouts: 0, avg: 1, games: 1, from: '20260601', to: '20260601',
      recent: [{ date: '20260601', inning: 1, half: 'top', text: '중견수 앞 1루타' }]
    })

    save(GAME_ID, FIRST.map((line) => line.replace('중견수 앞 1루타', '중견수 플라이 아웃')), FIRST_BOTTOM, SECOND)
    expect(getMatchupRecord(batter, pitcher, '20260601', db)).toMatchObject({ plateAppearances: 1, hits: 0, avg: 0 })
  })

  it('adds up games up to the given day, newest first', () => {
    save(GAME_ID, FIRST, FIRST_BOTTOM, SECOND)
    save('20260602LGHT0', FIRST.map((line) => line.replace('중견수 앞 1루타', '볼넷')), FIRST_BOTTOM, SECOND)
    expect(getMatchupRecord(batter, pitcher, '20260602', db)).toMatchObject({
      plateAppearances: 2, atBats: 1, walks: 1, avg: 1, games: 2, from: '20260601', to: '20260602',
      recent: [{ text: '볼넷' }, { text: '중견수 앞 1루타' }]
    })
    expect(getMatchupRecord(batter, pitcher, '20260601', db)?.plateAppearances).toBe(1)
  })

  it('follows a player to a new team only through the stored roster id', () => {
    save(GAME_ID, FIRST, FIRST_BOTTOM, SECOND)
    const moved = { ...batter, teamId: 'SS' }
    expect(getMatchupRecord(moved, pitcher, '20270401', db)).toBeNull()
    addToRoster('1', '홍창기', 'LG', 2026)
    expect(getMatchupRecord(moved, pitcher, '20270401', db)?.plateAppearances).toBe(1)
  })

  it('leaves out a name shared by two teammates', () => {
    save(GAME_ID, FIRST, FIRST_BOTTOM, SECOND)
    addToRoster('2', '양현종', 'HT', 2026)
    expect(getMatchupRecord(batter, pitcher, '20260601', db)).not.toBeNull()
    expect(getMatchupRecord(batter, { ...pitcher, playerId: null }, '20260601', db)).not.toBeNull()
    addToRoster('9', '양현종', 'HT', 2026)
    expect(getMatchupRecord(batter, pitcher, '20260601', db)).toBeNull()
    expect(getMatchupRecord(batter, { ...pitcher, playerId: null }, '20260601', db)).toBeNull()
  })
})

describe('from a saved file to the response', () => {
  const tempDirs: string[] = []
  beforeEach(resetGameServiceTestState)
  afterEach(() => cleanupGameServiceTestState(tempDirs))

  it('imports with the command and shows the pair now facing each other', async () => {
    seedPitcherRecord(tempDirs, 'baseball-live-kr-matchup-')
    const dir = mkdtempSync(join(tmpdir(), 'saved-live-text-'))
    tempDirs.push(dir)
    writeFileSync(join(dir, 'game.html'), savedPage([...FIRST, ...FIRST_BOTTOM, ...SECOND, ...END]))
    const run = (...args: string[]) =>
      execFileSync('npx', ['tsx', 'scripts/import-saved-live-text.ts', dir, ...args], { encoding: 'utf8' })
    const current = async () => {
      mockGameList.mockResolvedValue({
        game: [{
          G_ID: `${TEST_DATE}LGHT0`, G_DT: TEST_DATE, G_TM: '17:00', AWAY_ID: 'LG', HOME_ID: 'HT', AWAY_NM: 'LG', HOME_NM: 'KIA',
          GAME_STATE_SC: '2', GAME_INN_NO: 3, GAME_TB_SC: 'B', T_P_NM: '임찬규', T_P_ID: 1, B_P_NM: '김도영', B_P_ID: 2
        }]
      })
      const { games } = await getTodayGames(TEST_INPUT_DATE)
      return games.find((game) => game.gameId === `${TEST_DATE}LGHT0`)?.current
    }

    expect(run()).toContain(`${GAME_ID}: 2회초까지 4타석`)
    const db = openDatabase()
    expect(db.prepare('select count(*) as count from plate_appearances').get()).toEqual({ count: 0 })
    db.close()

    expect(run('--write')).toContain('1경기를 저장했어요')
    expect((await current())?.matchup).toMatchObject({ plateAppearances: 1, homeRuns: 1, avg: 1 })
  })

  it('leaves the matchup empty when the pair has no stored plate appearance', async () => {
    seedPitcherRecord(tempDirs, 'baseball-live-kr-no-matchup-')
    mockGameList.mockResolvedValue({
      game: [{
        G_ID: `${TEST_DATE}LGHT0`, G_DT: TEST_DATE, AWAY_ID: 'LG', HOME_ID: 'HT', AWAY_NM: 'LG', HOME_NM: 'KIA',
        GAME_STATE_SC: '2', GAME_INN_NO: 3, GAME_TB_SC: 'T', T_P_NM: '홍창기', B_P_NM: '양현종'
      }]
    })
    const { games } = await getTodayGames(TEST_INPUT_DATE)
    expect(games.find((game) => game.status === 'live')?.current).toMatchObject({ batter: '홍창기', matchup: null })
  })
})
