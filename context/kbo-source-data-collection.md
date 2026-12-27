# KBO 추가 소스 데이터 수집

작성일: 2026-06-22
상태: Working v0.1
관련 Linear: KBO-28

## 1. 목적

UI 실사용 검증 전에 원천 데이터를 폭넓게 확보한다. 날짜별 KBO game/schedule/standings와 영문 선수 리더보드 HTML을 한 번에 수집하고, 후속 mapper/fixture 승격에 쓸 manifest를 남긴다.

## 2. 빠른 실행

여러 날짜 game/schedule/standings 수집:

```bash
cd backend-spike
npm run collect:source -- --dates 20260614,20260621,20260622,20260623 --write
```

선수 기록 원천까지 함께 수집:

```bash
cd backend-spike
npm run collect:source -- --dates 20260614,20260621,20260622,20260623 --include-player-records --write
```

팀/선수/리그 세부 기록 원천까지 함께 수집:

```bash
cd backend-spike
npm run collect:source -- --dates 20260621 --include-player-records --include-extra-records --write
```

TOP5/관중 리그 데이터를 구조화 추출:

```bash
cd backend-spike
npm run extract:league-records -- --year 2026 --run-id league-records-YYYYMMDD
```

생성물:

```text
backend-spike/artifacts/source-collection/<run-id>/manifest.json
backend-spike/artifacts/source-collection/<run-id>/dates/<YYYYMMDD>/source-normalized.json
backend-spike/artifacts/source-collection/<run-id>/dates/<YYYYMMDD>/team-records.json
backend-spike/artifacts/source-collection/<run-id>/player-records/batting-latest.html
backend-spike/artifacts/source-collection/<run-id>/player-records/batting-records-latest.json
backend-spike/artifacts/source-collection/<run-id>/player-records/batting-korean-source-latest.html
backend-spike/artifacts/source-collection/<run-id>/player-records/batting-korean-detail-latest.html
backend-spike/artifacts/source-collection/<run-id>/player-records/pitching-latest.html
backend-spike/artifacts/source-collection/<run-id>/player-records/pitching-records-latest.json
backend-spike/artifacts/source-collection/<run-id>/player-records/pitching-korean-source-latest.html
backend-spike/artifacts/source-collection/<run-id>/player-records/pitching-korean-detail-latest.html
backend-spike/artifacts/source-collection/<run-id>/extra-records/team/*.html
backend-spike/artifacts/source-collection/<run-id>/extra-records/team/*.json
backend-spike/artifacts/source-collection/<run-id>/extra-records/player/*.html
backend-spike/artifacts/source-collection/<run-id>/extra-records/player/*.json
backend-spike/artifacts/source-collection/<run-id>/extra-records/league/*.html
backend-spike/artifacts/source-collection/<run-id>/extra-records/league/*.json
backend-spike/artifacts/league-record-data/<run-id>/top5.json
backend-spike/artifacts/league-record-data/<run-id>/crowd-team.json
backend-spike/artifacts/league-record-data/<run-id>/manifest.json
```

## 3. 수집 내용

날짜별 수집:

- `GetKboGameDate`
- `GetKboGameList`
- `GetScheduleList`
- normalized month games
- requested-date normalized games
- `TeamRankDaily` standings
- parsed team record JSON: rank, wins, losses, draws, win rate, games back, recent 10, streak

선수 기록 수집:

- `eng.koreabaseball.com/stats/battingLeaders.aspx`
- `eng.koreabaseball.com/stats/pitchingLeaders.aspx`
- 한국어 이름 보정용 `www.koreabaseball.com/Record/Player/HitterBasic/Basic1.aspx`
- 한국어 이름 보정용 `www.koreabaseball.com/Record/Player/PitcherBasic/Basic1.aspx`
- 한국어 세부 stat 보정용 `www.koreabaseball.com/Record/Player/HitterBasic/Basic2.aspx`
- 한국어 세부 stat 보정용 `www.koreabaseball.com/Record/Player/PitcherBasic/Detail2.aspx`
- raw HTML
- parsed batting record JSON: rank, games, PA, AB, R, H, 2B, 3B, HR, TB, RBI, SB, CS, SAC, SF, AVG, BB, SO, OBP, SLG, OPS
- parsed pitching record JSON: rank, games, CG, SHO, W, L, SV, HLD, PCT, PA, NP, IP outs, hits/extra-base allowed, HR, ERA, WHIP, detail rate stats
- 영문 source의 `playerId`를 기준으로 한국어 기록 페이지 이름과 세부 stat을 매칭해 `playerName`은 한글로 저장
- local DB upsert 결과 검증용 raw source 저장

추가 기록 소스 수집:

- 팀 타격: `Record/Team/Hitter/Basic1.aspx`, `Basic2.aspx`
- 팀 투수: `Record/Team/Pitcher/Basic1.aspx`, `Basic2.aspx`
- 팀 수비/주루: `Record/Team/Defense/Basic.aspx`, `Record/Team/Runner/Basic.aspx`
- 선수 타격: `Record/Player/HitterBasic/Basic2.aspx`, `Detail1.aspx`
- 선수 투수: `Record/Player/PitcherBasic/Basic2.aspx`, `Detail1.aspx`, `Detail2.aspx`
- 선수 수비/주루: `Record/Player/Defense/Basic.aspx`, `Record/Player/Runner/Basic.aspx`
- 리그 컨텍스트: `Record/Ranking/Top5.aspx`, `Record/Expectation/WeekList.aspx`, `Record/Crowd/GraphTeam.aspx`
- 각 페이지별 raw HTML과 table/row/column metadata JSON

옵션:

- `--include-extra-records`: 위 세부 기록 전체 수집
- `--extra-records all` 또는 `--extra-records ' all '`: 전체 세부 기록 수집
- `--extra-records team`: 팀 기록만 수집
- `--extra-records player`: 선수 세부 기록만 수집
- `--extra-records team-hitter-basic1,player-pitcher-detail1`: 특정 id만 수집
- 알 수 없는 `--extra-records` 값은 실패 처리
- 빈 `--extra-records` 값은 실패 처리
- 외부 KBO HTTP 요청은 timeout과 제한적 retry로 보호하며, 네트워크 예외/timeout뿐 아니라 429/5xx도 retry 대상으로 처리
- 선수 기록 한글명 매칭이 실패하면 영어명 fallback 없이 실패 처리
- 한글명 보정용 KBO HTML/metadata도 artifact로 저장
- 세부 기록 소스 중 일부가 실패해도 manifest에 `status: failed`로 남기고 나머지는 보존
- artifact 출력 경로는 lexical path와 기존 symlink realpath 기준 모두 artifacts root 밖으로 나가지 못하게 검증

구조화 리그 데이터 추출:

- TOP5 HTML에서 카테고리/선수/순위/팀/값을 JSON으로 추출
- 관중 현황은 KBO `GetCrowdTeam` JSON endpoint를 호출해 저장

## 4. 날짜 선정 기준

우선 수집 후보:

- `20260614`: cancelled catalog가 있는 날짜
- `20260621`: 최근 완료 경기 5개가 있는 날짜
- `20260622`: 경기 없는 월요일/휴식일 검증
- `20260623`: 예정 경기/다음 경기 검증 후보

추가 후보:

- live 경기 진행 중 날짜
- 우천 지연/취소 발생 날짜
- 더블헤더 발생 날짜
- 포스트시즌/올스타처럼 schedule shape가 달라질 수 있는 날짜

## 5. 수집 후 판정

manifest에서 확인한다.

- `rawGames`: 요청 날짜의 KBO raw game count
- `requestedScheduleGames`: 요청 날짜 schedule count
- `requestedNormalizedGames`: 요청 날짜 normalized game count
- `normalizedGames`: 월 단위 merged normalized game count
- `standings`: standings count, 정상은 10
- `statuses`: final/scheduled/live/cancelled/delayed 분포
- `playerSources[].parsedRecords`: batting/pitching parser가 추출한 선수 수

## 6. 보존 정책

`artifacts/source-collection/`은 수집 산출물이며 git에는 넣지 않는다. 회귀 가치가 있는 날짜만 선별해 `backend-spike/fixtures/catalog/` 또는 `backend-spike/fixtures/202606-completed/`로 승격한다.

## 7. 자동 DB 수집

Updated: 2026-12-27

- `NODE_ENV=production` backend는 매일 02:10 KST에 전날까지의 최근 7일(KST, `BASEBALL_LIVE_KR_AUTO_COLLECT_WINDOW_DAYS`로 조정)을 하루씩 순차 자동 수집한다. 개발/테스트에서는 `BASEBALL_LIVE_KR_AUTO_COLLECT_ENABLED=1`일 때만 동작한다.
- 날짜별로 일정(월 1회 캐시)/게임 목록/일별 순위를 순차 요청하고, 선수 기록 6개 페이지는 실행당 한 번만 이어서 요청한다. 기본 요청 간격은 1.5초다.
- DB 반영: `games`, `game_snapshots`, `team_season_records`, `players`, `player_batting_season_records`, `player_pitching_season_records`, `raw_sources`.
- 성공 날짜는 `collection_day_stats`(migration 6)에 날짜별 요청 수/소요 시간/행 수/상태 분포/오류와 함께 기록하고, 이후 실행에서 이미 성공한 날짜는 건너뛴다. 실행 단위 결과는 `collection_runs`(migration 5)에 from/to/window/집계 summary JSON으로 저장한다.
- 로그: scheduler가 계획(요청/대기/건너뜀 날짜), 날짜별 저장/실패, 선수 기록 결과, 최종 집계(수집/건너뜀/실패 날짜 수, 게임·스냅샷·팀 순위 합계, 요청 수, 소요 시간)를 구조화 로그로 남긴다. CLI는 `[collect:auto]` 진행/집계 로그와 전체 summary JSON을 출력한다.
- 실패는 15분 간격 최대 3회 재시도 후 다음 날 스케줄로 넘기며, 재시도 시 성공한 날짜는 건너뛴다. 다음 날 window에도 실패한 날짜가 포함되어 다시 시도된다.
- 수동 CLI: `npm run collect:auto -- --date YYYYMMDD --delay-ms 2000` (`--dates`, `--from/--to`, `--to`+`--days`, `--force`, `--no-player-records` 지원). 기본 대상은 어제까지 최근 7일이며 이미 성공한 날짜는 건너뛴다. 자세한 환경변수는 `docs/dev.md` 참고.
- 검증(2026-12-27): typecheck, `npm test` 38 files/226 tests, `npm run build` 통과.
- 실제 원격 KBO 7일 수집(`--to 20261003 --days 7 --delay-ms 2000`): 20260927~20261003 7/7 날짜 성공, games 23, snapshots 23, team records 70, 요청 22회, 43,572ms, player records batting 20/pitching 18. `collection_runs` 1행(집계 summary 포함), `collection_day_stats` 7행 저장 확인. 로컬 DB 최종: games 23, game_snapshots 28(과거 20261003 5건 포함 append), team_season_records 92, players 38, batting 20, pitching 18, raw_sources 60, migration 6 적용.
- 재실행 중복 방지 확인(`--no-player-records`): 7일 모두 skipped, 원격 요청 0회, 소요 1ms, `collection_runs`에 manual-cli 실행 1행 추가 기록.
