import { mkdtempSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

vi.mock('../src/clients/kboClient.js', () => ({
  fetchKboGameDate: vi.fn(),
  fetchKboGameList: vi.fn(),
  fetchKboLiveTextView: vi.fn(),
  fetchKboPitcherRecordAnalysis: vi.fn(),
  fetchKboScheduleList: vi.fn(),
  fetchKboTeamRankDailyPage: vi.fn()
}))

import { fetchKboGameList, fetchKboScheduleList, fetchKboTeamRankDailyPage } from '../src/clients/kboClient.js'
import { closeDatabase, getDatabase } from '../src/db/database.js'
import {
  hasSuccessfulCollectionDay,
  listRecentCollectionDayStats
} from '../src/repositories/collectionDayStatRepository.js'
import { listLatestGameSnapshots } from '../src/repositories/gameSnapshotRepository.js'
import { getPlayerSeasonRecord } from '../src/repositories/playerRecordRepository.js'
import { listTeamSeasonRecords } from '../src/repositories/teamRecordRepository.js'
import {
  RequestThrottle,
  collectDailySource,
  collectSourceDates,
  type CollectionProgressEvent
} from '../src/services/sourceCollectionService.js'
import {
  buildMonthGameList,
  buildMonthScheduleList,
  TEST_DATE,
  TEST_GAME_ID,
  TEST_NEXT_DATE
} from './gameServiceTestSupport.js'

const mockGameList = vi.mocked(fetchKboGameList)
const mockScheduleList = vi.mocked(fetchKboScheduleList)
const mockTeamRankDailyPage = vi.mocked(fetchKboTeamRankDailyPage)

const TEAM_RANK_HTML = `
<table class="tData">
  <tbody>
    <tr><td>1</td><td>LG</td><td>65</td><td>41</td><td>24</td><td>0</td><td>0.631</td><td>0</td><td>7승0무3패</td><td>2승</td></tr>
    <tr><td>2</td><td>KT</td><td>65</td><td>38</td><td>27</td><td>0</td><td>0.585</td><td>3</td><td>6승0무4패</td><td>1승</td></tr>
  </tbody>
</table>`

const BATTING_LEADERS_HTML = `
<table summary="batting leaders">
  <tbody>
    <tr>
      <td title="RK">1</td>
      <td title="PLAYER"><a href="/Teams/PlayerInfoHitter/Summary.aspx?pcode=66606">CHOI Won Jun</a></td>
      <td title="TEAM">KT</td>
      <td title="AVG">0.381</td>
      <td title="G">65</td>
      <td title="PA">312</td>
      <td title="AB">265</td>
      <td title="R">59</td>
      <td title="H">101</td>
      <td title="2B">20</td>
      <td title="3B">2</td>
      <td title="HR">5</td>
      <td title="TB">140</td>
      <td title="RBI">37</td>
      <td title="SB">15</td>
      <td title="CS">6</td>
      <td title="SAC">3</td>
      <td title="SF">3</td>
    </tr>
  </tbody>
</table>`

const PITCHING_LEADERS_HTML = `
<table summary="Pitching leaders">
  <tbody>
    <tr>
      <td title="RK">1</td>
      <td title="PLAYER"><a href="/Teams/PlayerInfoPitcher/Summary.aspx?pcode=55633">OLLER Adam</a></td>
      <td title="TEAM">KIA</td>
      <td title="ERA">2.58</td>
      <td title="G">14</td>
      <td title="CG">1</td>
      <td title="SHO">1</td>
      <td title="W">7</td>
      <td title="L">5</td>
      <td title="SV">0</td>
      <td title="HLD">0</td>
      <td title="PCT">0.583</td>
      <td title="PA">344</td>
      <td title="NP">1314</td>
      <td title="IP">87 1/3</td>
      <td title="H">56</td>
      <td title="2B">6</td>
      <td title="3B">2</td>
      <td title="HR">6</td>
    </tr>
  </tbody>
</table>`

const KOREAN_HITTER_BASIC1_HTML = `
<table><tbody><tr>
  <td><a href="/Record/Player/HitterDetail/Basic.aspx?playerId=66606">최원준</a></td>
</tr></tbody></table>`

const KOREAN_PITCHER_BASIC1_HTML = `
<table><tbody><tr>
  <td>1</td>
  <td><a href="/Record/Player/PitcherDetail/Basic.aspx?playerId=55633">올러</a></td>
  <td>KIA</td>
  <td data-id="ERA_RT">2.58</td>
  <td data-id="BB_CN">27</td>
  <td data-id="KK_CN">92</td>
  <td data-id="ER_CN">25</td>
  <td data-id="WHIP_RT">0.95</td>
</tr></tbody></table>`

const KOREAN_HITTER_DETAIL_HTML = `
<table><tbody><tr>
  <td>1</td>
  <td><a href="/Record/Player/HitterDetail/Basic.aspx?playerId=66606">최원준</a></td>
  <td>KT</td>
  <td data-id="HRA_RT">0.379</td>
  <td data-id="BB_CN">39</td>
  <td data-id="KK_CN">47</td>
  <td data-id="SLG_RT">0.529</td>
  <td data-id="OBP_RT">0.459</td>
  <td data-id="OPS_RT">0.988</td>
</tr></tbody></table>`

const KOREAN_PITCHER_DETAIL_HTML = `
<table><tbody><tr>
  <td>1</td>
  <td><a href="/Record/Player/PitcherDetail/Basic.aspx?playerId=55633">올러</a></td>
  <td>KIA</td>
  <td data-id="ERA_RT">2.58</td>
  <td data-id="GAME_KK_RT">9.48</td>
  <td data-id="GAME_BB_RT">2.78</td>
  <td data-id="BB_KK_RT">3.41</td>
  <td data-id="OOBP_RT">0.260</td>
  <td data-id="OSLG_RT">0.275</td>
  <td data-id="OOPS_RT">0.535</td>
</tr></tbody></table>`

describe('sourceCollectionService', () => {
  const tempDirs: string[] = []

  beforeEach(() => {
    vi.clearAllMocks()
    delete process.env.BASEBALL_LIVE_KR_DB_ENABLED
    delete process.env.BASEBALL_LIVE_KR_DB_PATH
    delete process.env.BASEBALL_LIVE_KR_DB_DISABLED
    const { nextGameId, scheduleList } = buildMonthScheduleList()
    mockScheduleList.mockResolvedValue(scheduleList)
    mockGameList.mockImplementation(async (date) => buildMonthGameList(date, nextGameId))
    mockTeamRankDailyPage.mockResolvedValue(TEAM_RANK_HTML)
  })

  afterEach(() => {
    vi.unstubAllGlobals()
    closeDatabase()
    delete process.env.BASEBALL_LIVE_KR_DB_ENABLED
    delete process.env.BASEBALL_LIVE_KR_DB_PATH
    delete process.env.BASEBALL_LIVE_KR_DB_DISABLED
    for (const dir of tempDirs.splice(0)) {
      rmSync(dir, { recursive: true, force: true })
    }
  })

  function enableTempDatabase(prefix: string): void {
    process.env.BASEBALL_LIVE_KR_DB_ENABLED = '1'
    const dir = mkdtempSync(join(tmpdir(), prefix))
    tempDirs.push(dir)
    process.env.BASEBALL_LIVE_KR_DB_PATH = join(dir, 'test.sqlite')
  }

  it('spaces requests from the end of one call to the start of the next', async () => {
    let clock = 1_000
    const waits: number[] = []
    const throttle = new RequestThrottle(1_500, {
      clock: () => clock,
      wait: async (ms) => {
        waits.push(ms)
        clock += ms
      }
    })

    await throttle.run(async () => {
      clock += 200
      return 'first'
    })
    const second = await throttle.run(async () => {
      clock += 300
      return 'second'
    })

    expect(second).toBe('second')
    expect(waits).toEqual([1_500])
  })

  it('collects one requested day and stores games, snapshots, and team records', async () => {
    enableTempDatabase('baseball-live-kr-collect-day-')

    const summary = await collectDailySource(TEST_DATE, { delayMs: 0 })

    expect(summary).toMatchObject({
      date: TEST_DATE,
      scheduleGames: 1,
      gameListGames: 1,
      games: 1,
      snapshots: 1,
      teamRecords: 2,
      statuses: { final: 1 },
      requestCount: 3
    })
    expect(summary.durationMs).toBeGreaterThanOrEqual(0)
    expect(Date.parse(summary.finishedAt)).toBeGreaterThanOrEqual(Date.parse(summary.startedAt))
    expect(mockScheduleList).toHaveBeenCalledTimes(1)
    expect(mockScheduleList).toHaveBeenCalledWith('2026', '06')
    expect(mockGameList).toHaveBeenCalledTimes(1)
    expect(mockGameList).toHaveBeenCalledWith(TEST_DATE)
    expect(mockTeamRankDailyPage).toHaveBeenCalledWith(TEST_DATE)

    const snapshots = listLatestGameSnapshots(TEST_DATE)
    expect(snapshots).toHaveLength(1)
    expect(snapshots[0]).toMatchObject({
      gameId: TEST_GAME_ID,
      date: TEST_DATE,
      status: 'final',
      awayTeam: { id: 'LT' },
      homeTeam: { id: 'LG' },
      teamRecords: {
        away: null,
        home: { wins: 41, losses: 24, draws: 0, rank: 1, streak: '2승' }
      }
    })
    expect(listTeamSeasonRecords(TEST_DATE).map((record) => [record.teamId, record.wins])).toEqual([
      ['LG', 41],
      ['KT', 38]
    ])
    expect(hasSuccessfulCollectionDay(TEST_DATE)).toBe(true)
    expect(listRecentCollectionDayStats(5)).toEqual([expect.objectContaining({
      date: TEST_DATE,
      status: 'succeeded',
      requestCount: 3,
      scheduleGames: 1,
      gameListGames: 1,
      games: 1,
      snapshots: 1,
      teamRecords: 2,
      statuses: { final: 1 },
      errorMessage: null
    })])
  })

  it('runs dates sequentially, shares the monthly schedule request, and throttles every call', async () => {
    enableTempDatabase('baseball-live-kr-collect-days-')
    const waits: number[] = []
    const wait = vi.fn(async (ms: number) => {
      waits.push(ms)
    })

    const result = await collectSourceDates([TEST_DATE, TEST_NEXT_DATE], {
      delayMs: 60_000,
      wait
    })

    expect(result.dates.map((summary) => [summary.date, summary.games])).toEqual([
      [TEST_DATE, 1],
      [TEST_NEXT_DATE, 1]
    ])
    expect(result.requestedDates).toEqual([TEST_DATE, TEST_NEXT_DATE])
    expect(result.skippedDates).toEqual([])
    expect(result.failures).toEqual([])
    expect(result.totals).toMatchObject({
      requestedDates: 2,
      collectedDates: 2,
      skippedDates: 0,
      failedDates: 0,
      scheduleGames: 2,
      gameListGames: 2,
      games: 2,
      snapshots: 2,
      teamRecords: 4
    })
    expect(result.requestCount).toBe(5)
    expect(result.playerRecords).toBeNull()
    expect(mockScheduleList).toHaveBeenCalledTimes(1)
    expect(mockGameList.mock.calls.map(([date]) => date)).toEqual([TEST_DATE, TEST_NEXT_DATE])
    expect(mockTeamRankDailyPage.mock.calls.map(([date]) => date)).toEqual([TEST_DATE, TEST_NEXT_DATE])
    expect(wait).toHaveBeenCalledTimes(4)
    expect(waits.every((ms) => ms > 0)).toBe(true)
  })

  it('skips dates that already succeeded when skipCollected is enabled', async () => {
    enableTempDatabase('baseball-live-kr-skip-collected-')
    await collectDailySource(TEST_DATE, { delayMs: 0 })
    vi.clearAllMocks()

    const events: CollectionProgressEvent[] = []
    const result = await collectSourceDates([TEST_DATE, TEST_NEXT_DATE], {
      delayMs: 0,
      skipCollected: true,
      onProgress: (event) => {
        events.push(event)
      }
    })

    expect(result.skippedDates).toEqual([TEST_DATE])
    expect(result.dates.map((summary) => summary.date)).toEqual([TEST_NEXT_DATE])
    expect(result.totals).toMatchObject({
      requestedDates: 2,
      collectedDates: 1,
      skippedDates: 1,
      failedDates: 0
    })
    expect(events[0]).toEqual({ type: 'dateSkipped', date: TEST_DATE })
    expect(mockGameList.mock.calls.map(([date]) => date)).toEqual([TEST_NEXT_DATE])
    expect(mockTeamRankDailyPage.mock.calls.map(([date]) => date)).toEqual([TEST_NEXT_DATE])
    expect(mockScheduleList).toHaveBeenCalledTimes(1)
  })

  it('records failed day statistics and continues with remaining dates', async () => {
    enableTempDatabase('baseball-live-kr-day-failure-')
    const { nextGameId } = buildMonthScheduleList()
    mockGameList.mockImplementation(async (date) => {
      if (date === TEST_DATE) {
        throw new Error('game list unavailable')
      }
      return buildMonthGameList(date, nextGameId)
    })

    const result = await collectSourceDates([TEST_DATE, TEST_NEXT_DATE], { delayMs: 0 })

    expect(result.dates.map((summary) => summary.date)).toEqual([TEST_NEXT_DATE])
    expect(result.failures).toEqual([expect.objectContaining({
      date: TEST_DATE,
      error: 'game list unavailable'
    })])
    expect(result.totals).toMatchObject({
      requestedDates: 2,
      collectedDates: 1,
      skippedDates: 0,
      failedDates: 1
    })
    expect(hasSuccessfulCollectionDay(TEST_DATE)).toBe(false)
    expect(hasSuccessfulCollectionDay(TEST_NEXT_DATE)).toBe(true)
    expect(listRecentCollectionDayStats(5)).toEqual(expect.arrayContaining([
      expect.objectContaining({
        date: TEST_DATE,
        status: 'failed',
        games: 0,
        snapshots: 0,
        errorMessage: 'game list unavailable'
      }),
      expect.objectContaining({
        date: TEST_NEXT_DATE,
        status: 'succeeded',
        games: 1,
        snapshots: 1,
        errorMessage: null
      })
    ]))
  })

  it('collects Korean player season records and raw pages once for the run', async () => {
    enableTempDatabase('baseball-live-kr-collect-players-')
    const pages = new Map([
      ['https://eng.koreabaseball.com/stats/battingLeaders.aspx', BATTING_LEADERS_HTML],
      ['https://eng.koreabaseball.com/stats/pitchingLeaders.aspx', PITCHING_LEADERS_HTML],
      ['https://www.koreabaseball.com/Record/Player/HitterBasic/Basic1.aspx', KOREAN_HITTER_BASIC1_HTML],
      ['https://www.koreabaseball.com/Record/Player/PitcherBasic/Basic1.aspx', KOREAN_PITCHER_BASIC1_HTML],
      ['https://www.koreabaseball.com/Record/Player/HitterBasic/Basic2.aspx', KOREAN_HITTER_DETAIL_HTML],
      ['https://www.koreabaseball.com/Record/Player/PitcherBasic/Detail2.aspx', KOREAN_PITCHER_DETAIL_HTML]
    ])
    const fetchMock = vi.fn(async (input: string | URL | Request) => {
      const url = typeof input === 'string' ? input : input instanceof URL ? input.toString() : input.url
      const page = pages.get(url)
      return new Response(page ?? 'not found', { status: page === undefined ? 404 : 200 })
    })
    vi.stubGlobal('fetch', fetchMock)

    const result = await collectSourceDates([TEST_DATE], {
      delayMs: 0,
      includePlayerRecords: true,
      playerRecordDate: TEST_DATE
    })

    expect(result.playerRecords).toEqual({
      date: TEST_DATE,
      batting: 1,
      pitching: 1,
      koreanNameCandidates: { batting: 1, pitching: 1 },
      koreanDetailStats: { batting: 1, pitching: 1 }
    })
    expect(fetchMock).toHaveBeenCalledTimes(6)

    expect(getPlayerSeasonRecord('66606', 2026, TEST_DATE)).toMatchObject({
      playerName: '최원준',
      batting: { walks: 39, strikeouts: 47, ops: 0.988 }
    })
    expect(getPlayerSeasonRecord('55633', 2026, TEST_DATE)).toMatchObject({
      playerName: '올러',
      pitching: {
        walks: 27,
        strikeouts: 92,
        earned_runs: 25,
        whip: 0.95,
        strikeouts_per_nine: 9.48,
        walks_per_nine: 2.78,
        strikeout_walk_ratio: 3.41,
        opponent_ops: 0.535
      }
    })

    const db = getDatabase()
    const rawSources = db.prepare(`
      select source, endpoint from raw_sources order by endpoint
    `).all() as { source: string, endpoint: string }[]
    expect(rawSources).toEqual(expect.arrayContaining([
      { source: 'kbo-official-eng', endpoint: 'BattingLeaders' },
      { source: 'kbo-official-eng', endpoint: 'PitchingLeaders' },
      { source: 'kbo-official-kr', endpoint: 'HitterBasic' },
      { source: 'kbo-official-kr', endpoint: 'PitcherBasic' },
      { source: 'kbo-official-kr', endpoint: 'HitterBasic2' },
      { source: 'kbo-official-kr', endpoint: 'PitcherDetail2' }
    ]))
  })
})
