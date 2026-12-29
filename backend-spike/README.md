# Baseball LIVE KR Backend Spike

Fastify 기반 Baseball LIVE KR backend spike 뼈대입니다.

## 목적
- 공식 KBO 웹서비스 호출 검증
- raw 응답 → 앱용 normalized JSON 변환 실험
- polling 기반 실시간 상태 변화 확인
- fixture/log 수집으로 live 필드 매핑 검증 준비

## 실행

```bash
npm install
npm run dev
```

진행 중 경기 UI 테스트용 단일 live fixture를 반환하려면:

```bash
KBO_USE_TEST_LIVE_GAME=1 npm run dev
```

이 모드에서 `/games/today`는 실제 KBO source를 호출하지 않고 `status: "live"` 경기 1개를 반환합니다.

운영 전환 준비용 cache 환경변수:

```bash
KBO_CACHE_TTL_GAME_IDLE_SEC=60
KBO_CACHE_TTL_GAME_LIVE_SEC=5
KBO_CACHE_STALE_IF_ERROR_SEC=600
```

`/games/today`와 `/v1/games/today`는 같은 날짜 요청을 짧게 cache하고, 동일 date에 대한 동시 요청은 하나의 KBO source 요청으로 deduplicate합니다. source 오류가 발생해도 stale window 안의 cache가 있으면 stale 응답을 반환합니다.

한 달 일정 가운데 요청한 날짜의 GameList만 위 TTL로 다시 받습니다. 끝난 날은 6시간, 앞으로의 날은 30분, 일정표는 10분(지난달은 6시간) 동안 cache합니다. 다른 날짜의 요청이 실패하면 이전 값이나 일정표로 채우고 1분 뒤에 다시 시도하며, 결과를 모르는 지난 경기는 `unknown`으로 보냅니다.

`date`는 실제로 있는 날짜이면서 2025년부터 다음 해까지만 받습니다. 잘못된 입력은 `400`(`INVALID_DATE`, `INVALID_REQUEST`)으로 응답합니다. `raw_sources`에는 같은 요청의 응답을 최근 5개만 남깁니다.

DB foundation 환경변수:

```bash
BASEBALL_LIVE_KR_DB_PATH=.data/baseball-live-kr.sqlite
BASEBALL_LIVE_KR_DB_DISABLED=1
BASEBALL_LIVE_KR_DB_ENABLED=1
```

기본값은 `backend-spike/.data/baseball-live-kr.sqlite`입니다. KBO source 응답은 `raw_sources` table에 checksum 기준으로 중복 저장을 방지하며 기록됩니다. 테스트 환경에서는 기본 비활성화되며, 임시 실행에서 DB 기록을 끄려면 `BASEBALL_LIVE_KR_DB_DISABLED=1`, 테스트에서 명시적으로 켜려면 `BASEBALL_LIVE_KR_DB_ENABLED=1`을 사용합니다.

구장 날씨 환경변수:

```bash
BASEBALL_LIVE_KR_WEATHER_DISABLED=1
```

경기 응답의 `weather`는 Open-Meteo에서 받아 메모리에 저장해 둔 값입니다. 이 값을 `1`로 두면 조회하지 않고 항상 `null`을 반환합니다. 응답 형식과 이용 조건은 `context/ballpark-weather.md`에 있습니다.

## 검증

```bash
npm test
npm run typecheck
```

`npm test`에는 실제 KBO endpoint를 호출하는 live smoke 테스트가 포함됩니다. 기본 검증 날짜는 테스트 설정의 `TEST_DATE`이며, 다른 날짜를 보려면 아래처럼 지정합니다.

```bash
TEST_DATE=YYYYMMDD npm test
```

## 주요 엔드포인트
- `GET /health`
- `GET /ready`
- `GET /v1/health`
- `GET /v1/ready`
- `GET /games/today?date=YYYY-MM-DD`
- `GET /games/:gameId?date=YYYY-MM-DD`
- `GET /v1/games/today?date=YYYY-MM-DD`
- `GET /v1/games/:gameId?date=YYYY-MM-DD`
- `GET /standings?date=YYYY-MM-DD`
- `GET /v1/standings?date=YYYY-MM-DD`
- `GET /v1/teams/standings?date=YYYY-MM-DD`
- `GET /v1/players/search?q=NAME&season=YYYY`
- `GET /v1/players/:playerId/season?season=YYYY&date=YYYYMMDD`
- `GET /debug/source/today?date=YYYY-MM-DD`

## 스크립트

### 1) polling 로그 + snapshot 저장
```bash
npm run poll -- --date 2026-06-10 --interval 15 --iterations 20 --save-raw
```

생성물:
- `logs/polling/<date>/events.ndjson`
- `logs/polling/<date>/snapshots/*.normalized.json`
- `logs/polling/<date>/snapshots/*.raw.json` (`--save-raw` 사용 시)
- `fixtures/<date>/latest-normalized.json`
- `fixtures/<date>/latest-raw.json` (`--save-raw` 사용 시)
- `fixtures/<date>/changes/*.json` (변화가 있을 때만)

옵션:
- `--interval <sec>`: polling 간격
- `--iterations <n>`: n회 실행 후 종료 (`0`이면 계속 실행)
- `--logs-dir <path>`: 로그 출력 경로 override
- `--fixtures-dir <path>`: fixture 출력 경로 override
- `--save-raw`: raw source snapshot도 저장
- `--no-save-snapshots`: per-tick snapshot 파일 저장 비활성화
- `--no-capture-on-change`: change fixture 저장 비활성화

repo root wrapper:

```bash
../scripts/run-baseball-live-kr-fixture-capture.sh 20260616
```

기본값:
- 30초 간격
- 480회 실행
- raw snapshot 저장
- `fixtures/live-<YYYYMMDD>/`에 최신 fixture 저장

### 2) 원천 응답 단건 dump + fixture 저장
```bash
npm run dump -- --date 2026-06-10 --write
```

생성물:
- `fixtures/<date>/dump/latest.json`
- `fixtures/<date>/dump/<timestamp>.json`

옵션:
- `--out-dir <path>`: dump 저장 경로 override
- `--write`: stdout 출력과 함께 fixture 파일 저장

### 3) 2026년 6월 완료 경기 raw dump

완료 경기 검증용 raw dump는 날짜별로 저장합니다.

```bash
npm run dump -- --date 2026-06-13 --write --out-dir fixtures/202606-completed/20260613
```

현재 저장 기준:
- `fixtures/202606-completed/<YYYYMMDD>/latest.json`
- 대상 날짜: 2026-06-02~2026-06-07, 2026-06-09~2026-06-13

Swift 테스트 fixture(`Packages/BaseballLiveKRCore/Tests/.../today-games-response.json`)는 앱 DTO 안정성 검증용으로 유지합니다.

### 4) 선수 기록 source HTML dump

```bash
npm run dump:players -- --kind all --write
npm run dump:players -- --kind batting --write
npm run dump:players -- --kind pitching --write
```

생성물:
- `fixtures/player-records-source/batting-latest.html`
- `fixtures/player-records-source/pitching-latest.html`
- timestamp별 `.html` / metadata `.json`

DB가 활성화된 일반 실행에서는 `raw_sources` table에도 `kbo-official-eng` source로 저장하고, leaders table을 parse해 `players`, `player_team_seasons`, batting/pitching season record table에 upsert합니다. 테스트 환경에서 DB 저장까지 확인하려면 `BASEBALL_LIVE_KR_DB_ENABLED=1`을 명시합니다.

### 5) 저장한 문자중계로 상대 전적 쌓기

브라우저로 직접 저장한 KBO 문자중계 페이지를 읽습니다. KBO에 요청을 보내지 않습니다.

```bash
npm run import:live-text -- ~/Downloads/문자중계          # 읽은 결과만 확인
npm run import:live-text -- ~/Downloads/문자중계 --write  # DB에 저장
```

- 저장 방법: Chrome 계열 브라우저에서 끝난 경기의 문자중계를 열고, 내용이 다 나온 뒤 `웹페이지, 전체`로 저장
- 폴더를 주면 그 안의 `.html` 파일을 모두 읽음. 경기 ID는 저장된 페이지나 파일 이름(`20260616HHNC0.html`)에서 찾고, 없으면 `--game`으로 지정
- DB 위치는 `BASEBALL_LIVE_KR_DB_PATH`이고, 없으면 `.data/baseball-live-kr.sqlite`
- 같은 경기를 다시 넣어도 두 번 세지 않음. 정규시즌이 아닌 경기는 넣지 않음

## 검증 팁
- `analysis`는 예정 경기에만 기록으로 만든 전망 문구를 담음. KBO 공식 글이 아니며 `origin: "rule"`로 구분함. 규칙은 `context/game-outlook-plan.md` 참고
- `current.matchup`은 저장된 타석만으로 계산한 타자와 투수의 상대 전적이며, 통산 기록이 아님. 저장된 타석이 없으면 `null`
- 문자중계에는 선수 ID가 없어 이름과 팀으로 찾음. 저장된 명단에서 같은 해 같은 팀에 동명이인이 있으면 제외함
- 경기 전 시간대에는 `changedGames: 0`이 정상일 수 있음
- 실제 live 검증은 경기 중 `events.ndjson`과 `changes/*.json`을 비교하면 됨
- `current`, `bases`, `count`, `inning` 변화가 잘 잡히는지 우선 확인
- `recentPlay`는 KBO source 문장 후보 필드가 있으면 우선 사용하고, 없으면 live 상황 요약 fallback을 생성함
- `playLog`는 live 경기의 KBO 문자중계 한 번의 응답에서 `recentPlay`와 함께 만들며, 이닝·타석별 최신순 최대 30개임. 추가 KBO 요청 없음
- `playLog.plays[].battedBall`은 문장에 적힌 타구 방향·종류·홈런 비거리만 담고, 없는 값은 `null`임. `contact: none`은 삼진·볼넷·사구
- `runners`는 `GetKboGameList`의 베이스별 타순에 같은 문자중계 응답의 이름을 붙인 값이며, 확실하지 않은 이름은 `null`임
- `defense`는 같은 문자중계 페이지의 박스스코어에서 읽은 수비 팀(`teamId`) 9명이며, 페이지와 경기 목록의 이닝이 다르면 전체가 `null`이고, 대타가 아직 수비에 들어가지 않은 자리 등은 `null`임
- `lineups`는 같은 박스스코어에서 읽은 양 팀의 현재 타순(포지션 코드, 오늘 타수·안타, 타석 결과 `results`)과 투수(오늘 투구 수·삼진)임. `results`는 문자중계 전체에서 읽고, 공식 타수와 맞지 않으면 `null`. 표를 읽지 못한 팀은 `null`
- live 경기의 `boxScore.linescore`는 같은 문자중계의 득점 문장을 이닝별로 센 값이며, 합계가 공식 점수와 맞을 때만 채움. 중계가 점수보다 늦으면 진행 중인 이닝만 `null`, 그 밖에 맞지 않으면 빈 배열임. `hits`·`errors`·`walks`는 박스스코어 합계이고 `walks`는 KBO 전광판처럼 몸에 맞는 볼을 포함함
- 문자중계 소스는 `src/services/playSources.ts`의 우선순위 목록으로 관리하고, 현재 승인된 소스는 KBO 하나임
- API 오류 응답은 `{ "error": { "code": "...", "message": "...", "statusCode": 400 } }` 형태로 표준화함

## 주의
- 현재는 spike scaffold 단계
- 실제 live polling 안정성/필드 매핑은 추가 검증 필요
- KBO endpoint는 브라우저 유사 헤더가 필요할 수 있음
