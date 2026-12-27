# 개발 및 검증

이 문서는 Baseball LIVE KR을 직접 개발하거나 배포 준비를 확인할 때 필요한 명령만 모아둡니다. 앱을 실행해 보고 싶은 경우에는 README의 `./scripts/baseball-live-kr.sh run`을 먼저 사용하세요.

## 빠른 명령

```bash
./scripts/baseball-live-kr.sh run
./scripts/baseball-live-kr.sh live
./scripts/baseball-live-kr.sh open
./scripts/baseball-live-kr.sh verify
./scripts/baseball-live-kr.sh package
./scripts/baseball-live-kr.sh deploy-backend
```

## 전체 로컬 검증

```bash
./scripts/verify-local.sh
```

이 명령은 아래 항목을 순서대로 검증합니다.

- backend-spike: 테스트, TypeScript 타입 검사, production build
- BaseballLiveKRCore, BaseballLiveKRDesignSystem, BaseballLiveKRFeatures: Swift package 테스트
- macOS: Xcode 단위 테스트
- iOS와 Widget: iOS Simulator용 Xcode build

Xcode target build를 제외하고 빠르게 확인:

```bash
SKIP_XCODE=1 ./scripts/verify-local.sh
```

## Swift package

```bash
cd Packages/BaseballLiveKRCore
swift test
```

```bash
cd Packages/BaseballLiveKRFeatures
swift test
```

## Xcode project

프로젝트 파일은 `project.yml`에서 생성합니다.

```bash
xcodegen generate
open BaseballLiveKR.xcodeproj
```

현재 포함 타깃:

- `BaseballLiveKRiOS`
- `BaseballLiveKRmacOS`
- `BaseballLiveKRWidgetExtension`

참고:

- 루트에 `BaseballLiveKR.xcworkspace`도 같이 두었지만, 현재 샌드박스의 `xcodebuild -workspace` 검증은 통과하지 못했습니다.
- 실제 빌드 검증은 `BaseballLiveKR.xcodeproj` 기준으로 수행했습니다.

로컬 검증에 사용한 Xcode 명령:

```bash
xcodebuild -scheme BaseballLiveKRmacOS -project BaseballLiveKR.xcodeproj -destination 'platform=macOS' -derivedDataPath .xcode/DerivedData build

xcodebuild -scheme BaseballLiveKRiOS -project BaseballLiveKR.xcodeproj -destination 'generic/platform=iOS Simulator' -derivedDataPath .xcode/DerivedData build
```

## 경기 데이터 설정

macOS 앱 기본 동작:

- `BASEBALL_LIVE_KR_BASE_URL`을 지정하지 않으면 `Production` preset의 경기 데이터를 사용합니다.
- 설정 화면에서 선택할 수 있는 preset은 `Production`뿐입니다. `Local`과 `Staging(Beta)`는 계정 기능이 준비되기 전까지 잠겨 있습니다. 선택 가능한 preset이 하나뿐인 동안에는 설정의 `서버` 탭에 preset 목록을 표시하지 않습니다.
- 내장 `Staging` preset의 기본 URL은 `http://127.0.0.1:17361`입니다. 별도 staging backend를 운영해 preset 잠금을 해제할 때만 의미가 있습니다.
- 현재 내장 `Production` preset의 기본 URL은 `https://api.baseball-live.kro.kr`입니다.
- macOS 앱은 로컬 개발 backend 접속을 위해 HTTP loopback ATS 예외를 포함합니다.
- 앱은 기본적으로 최신 경기 정보용 주소를 호출합니다.
- `BASEBALL_LIVE_KR_BASE_URL` 환경변수는 `Local` preset 주소에만 사용됩니다.
- `BASEBALL_LIVE_KR_STAGING_BASE_URL` 환경변수 또는 `defaults write kr.suhohan.baseballlivekr.macos baseball-live-kr.backend-staging-base-url <url>`로 Staging preset URL을 주입할 수 있습니다(별도 staging backend 운영 시). 이 값들은 저장소에 기록하지 않습니다.
- `BASEBALL_LIVE_KR_PRODUCTION_BASE_URL`을 지정하면 설정 화면의 Production preset 초기 URL로 사용합니다.
- Production preset은 `https://api.baseball-live.kro.kr`를 기본 URL로 사용합니다.
- staging을 http 포트로 직접 노출하는 경우 macOS는 ATS 예외로 접속할 수 있지만, iOS는 ATS 기본 정책상 http URL에 접속할 수 없습니다(https staging 또는 iOS ATS 예외 별도 작업 필요).

## BaseballLiveKR-Beta 앱

staging backend 테스트용 macOS 앱 변형입니다. 운영 앱과 번들 ID가 다르므로(`kr.suhohan.baseballlivekr.macos.beta`) 동시에 실행할 수 있고 설정도 따로 저장됩니다.

```bash
./scripts/baseball-live-kr.sh open-beta
```

- 창 제목과 메뉴바 항목 이름이 `BaseballLiveKR-Beta`로 표시됩니다(번들 CFBundleDisplayName에서 파생).
- 자동 업데이트는 꺼져 있습니다(`SUFeedURL`은 베타 앱캐스트 예약 URL, `SUScheduledCheckInterval=0`). 베타 빌드는 수동으로 설치합니다.
- 베타 앱도 운영 backend(`Production` preset)를 사용합니다. 백엔드는 production 단일로 운영합니다.
- 나중에 별도 staging backend를 운영하게 되면 아래의 `DEPLOY_ENV=staging` 배포 후 `BASEBALL_LIVE_KR_STAGING_BASE_URL`로 주소를 주입하고, 앱의 `Staging(Beta)` preset 잠금을 해제해 연결합니다.

## 데이터 서버만 실행

```bash
cd backend-spike
npm install
npm run dev
```

백그라운드 실행/종료:

```bash
./scripts/backend-start.sh
./scripts/backend-stop.sh
```

로그 확인:

```bash
tail -f backend-spike/logs/backend.log
```

Xcode 실행 전에 자동으로 백엔드를 켜고 싶으면 scheme의 `Run > Pre-actions`에 아래 스크립트를 넣습니다.

```bash
/Users/suhohan/Projects/baseball-live-kr/scripts/backend-start.sh
```

## 테스트용 경기 데이터 수집

경기 중 상황을 나중에 다시 확인할 수 있도록 저장:

```bash
./scripts/run-baseball-live-kr-fixture-capture.sh 20260616
```

저장 위치:

```text
backend-spike/logs/polling/<YYYYMMDD>/
backend-spike/fixtures/live-<YYYYMMDD>/
```

예정 경기 선발투수 시즌 기록만 수집해서 DB에 반영:

```bash
cd backend-spike
BASEBALL_LIVE_KR_DB_ENABLED=1 npm run collect:probable-pitchers -- --date 20260630 --write
```

## 자동 원천 데이터 수집

`NODE_ENV=production` backend는 매일 02:10 KST에 전날까지의 최근 7일(KST) KBO 원천 데이터를 하루씩 순차 조회해 SQLite에 반영합니다. 날짜별 게임/일정/순위를 먼저 수집하고 선수 기록은 실행당 한 번만 수집하며, 모든 원격 요청 사이에 기본 1.5초 간격을 둡니다. 성공한 날짜는 `collection_day_stats`에 남아 이후 실행에서 건너뛰고, 실행 단위 결과는 `collection_runs`에 summary JSON으로 저장됩니다. 실패는 15분 간격으로 최대 3회 재시도하며, 재시도 시 이미 성공한 날짜는 다시 조회하지 않습니다.

저장 대상:

- `games`, `game_snapshots`
- `team_season_records`
- `players`, `player_batting_season_records`, `player_pitching_season_records`
- `raw_sources`
- `collection_runs` (실행별 상태, 대상 날짜, started/finished, 집계 summary JSON)
- `collection_day_stats` (날짜별 성공/실패, 요청 수, 소요 시간, 게임/스냅샷/팀 순위 수, 상태별 게임 수, 오류 메시지)

로그:

- 서버 로그에 스케줄 시작/설정, 실행 계획(요청/대기/건너뜀 날짜), 날짜별 저장 결과와 실패, 선수 기록 결과, 실행 최종 집계(수집/건너뜀/실패 날짜 수, 게임·스냅샷·팀 순위 합계, 요청 수, 소요 시간)를 구조화 로그로 남깁니다.
- `collect:auto`는 진행 상황과 최종 집계를 stderr에 `[collect:auto]` prefix로, 전체 summary JSON을 stdout에 출력합니다.

주요 환경변수:

- `BASEBALL_LIVE_KR_AUTO_COLLECT_ENABLED=1|0` (production 기본 1, 그 외 기본 0)
- `BASEBALL_LIVE_KR_AUTO_COLLECT_HOUR_KST=2`
- `BASEBALL_LIVE_KR_AUTO_COLLECT_MINUTE_KST=10`
- `BASEBALL_LIVE_KR_AUTO_COLLECT_WINDOW_DAYS=7` (1~31)
- `BASEBALL_LIVE_KR_AUTO_COLLECT_DELAY_MS=1500`
- `BASEBALL_LIVE_KR_AUTO_COLLECT_INITIAL_DELAY_MS=2000`
- `BASEBALL_LIVE_KR_AUTO_COLLECT_RETRY_MS=900000`
- `BASEBALL_LIVE_KR_AUTO_COLLECT_PLAYER_RECORDS=1|0`

임의 날짜를 일별로 나눠 수동 수집(기본 대상은 어제까지 최근 `WINDOW_DAYS`일):

```bash
cd backend-spike
BASEBALL_LIVE_KR_DB_ENABLED=1 npm run collect:auto -- --date 20261003 --delay-ms 2000
BASEBALL_LIVE_KR_DB_ENABLED=1 npm run collect:auto -- --from 20261001 --to 20261003 --delay-ms 2000 --no-player-records
BASEBALL_LIVE_KR_DB_ENABLED=1 npm run collect:auto -- --to 20261003 --days 7 --delay-ms 2000
```

`--dates 20261001,20261002`처럼 날짜 목록을 지정할 수도 있습니다. 기본적으로 이미 성공한 날짜는 건너뛰며, 강제로 다시 수집하려면 `--force`를 붙입니다. `collect:auto`는 날짜를 순서대로 처리하며 월별 일정 요청은 실행 중 한 번만 재사용합니다.

## 배포 준비

macOS 배포와 원격 테스트 체크리스트는 `CONTEXT/macos-release-operations.md`를 기준으로 유지합니다.

Mac mini 테스트용 실행 파일 묶기:

```bash
./scripts/package-macmini-runtime.sh
```

Mac mini로 올리고 기본 실행 확인까지 진행:

```bash
SSH_TARGET=user@macmini.local REMOTE_DIR=/Users/suhohan/Projects/baseball-live-kr ./scripts/deploy-macmini-runtime.sh
```

외부 배포용 signed/notarized DMG 생성:

```bash
xcodebuild -project BaseballLiveKR.xcodeproj \
  -scheme BaseballLiveKRmacOS \
  -configuration Release \
  -destination 'platform=macOS' \
  -derivedDataPath .xcode/DerivedData \
  build

SIGN_IDENTITY='Developer ID Application: Your Name (TEAMID)' \
NOTARY_PROFILE=baseball-live-kr-notary \
./scripts/package-macos-dmg.sh
```

사전 요구사항은 Developer ID Application 인증서와 `xcrun notarytool store-credentials`로 저장한 keychain profile이다. `SIGN_IDENTITY`와 `NOTARY_PROFILE`을 지정하지 않으면 기존처럼 ad-hoc DMG를 만든다.

### Sparkle 자동 업데이트

macOS 앱은 Sparkle 2로 자동 업데이트를 제공한다. `project.yml`의 `packages`에 Sparkle 2.10.0이고 macOS 타깃에만 연결되어 있다.

- 앱 Info.plist(`BaseballLiveKRApp/macOS/Info.plist`)의 키:
  - `SUFeedURL`: `https://github.com/suho-han/baseball-live-kr/releases/latest/download/appcast.xml` (latest 릴리즈의 appcast로 리다이렉트되는 안정 URL)
  - `SUPublicEDKey`: EdDSA 공개키
  - `SUScheduledCheckInterval`: 3600 (1시간)
- EdDSA 사설키는 macOS keychain(`generate_keys`가 저장)과 GitHub `release` environment secret에만 둔다. 저장소에 절대 기록하지 않는다.

키 생성(1회, Sparkle CLI 도구 필요):

```bash
.build/sparkle-cli/bin/generate_keys
```

CLI 도구가 없으면 Sparkle 릴리즈 아카이브(`Sparkle-<version>.tar.xz`)를 `.build/sparkle-cli`에 풀어둔다. SPM 체크아웃에는 bin 도구가 포함되어 있지 않다.

DMG 패키징 시 `scripts/package-macos-dmg.sh`가 자동으로 `sign_update`로 DMG를 서명하고 `.build/transfer/appcast.xml`을 생성한다. 버전은 패키징되는 앱의 Info.plist에서 자동으로 읽는다(`VERSION` 환경변수로 강제 지정 가능). `sign_update`를 찾지 못하면 스크립트가 실패한다.

정식 릴리즈는 GitHub Actions의 `Release` workflow가 승인 후에 공개한다. 버전 규칙과 절차는 `context/macos-release-operations.md` 8절을 따른다. 로컬에서 만든 DMG는 테스트용이다.

`appcast.xml`은 릴리즈마다 새로 만들어 같은 이름으로 올라간다. 앱의 `SUFeedURL`이 latest 릴리즈를 가리키므로 별도 호스팅은 필요 없다.

### Sparkle 업데이트 테스트

실제 릴리즈 채널을 건드리지 않고 업데이트 흐름(감지 → 다운로드 → 설치 → 재시작)을 테스트한다.

```bash
./scripts/test-sparkle-update.sh
```

이 스크립트는:

1. 패키징된 DMG(`.build/transfer`)를 `.build/sparkle-test`로 복사하고, 현재 빌드 + 1을 광고하는 테스트 appcast를 만든다 (동일 EdDSA 키로 서명).
2. `http://127.0.0.1:8899` 로컬 서버로 피드를 서빙한다 (`PORT`로 변경 가능).
3. 앱을 `-sparkleTestFeedURL <url>` 런치 아규먼트와 함께 실행한다 — `SparkleUpdateModel`이 이 값을 받아 Info.plist의 `SUFeedURL` 대신 테스트 피드를 사용한다.

앱이 뜨면 설정 > 업데이트 > 업데이트 확인 (또는 자동 확인 프롬프트 허용). 광고 버전이 더 높으므로 Sparkle이 업데이트 대화상자를 띄우고, 설치를 누르면 로컬 DMG를 받아 설치 후 앱을 재시작한다. 테스트 종료는 Ctrl+C.

`APP_PATH`로 다른 앱 번들을 지정할 수 있다 (예: 설치 후 `APP_PATH=/Applications/BaseballLiveKR.app`). DMG에 광고 버전보다 낮은 실제 버전이 들어 있으므로, 설치 후 앱 버전은 그대로 0.1.1로 표시되는 것이 정상이다.

원격 backend 서버에 systemd user service로 자동 배포:

```bash
SSH_TARGET=user@backend.example.com \
REMOTE_DIR=/home/suhohan/baseball-live-kr-backend \
PORT=17361 \
./scripts/baseball-live-kr.sh deploy-backend
```

원격에 쓰기 전에 로컬에서 실행될 명령만 확인:

```bash
DRY_RUN=1 ./scripts/deploy-remote-backend.sh
```

### staging(beta) backend 배포

> 현재는 staging 인스턴스를 운영하지 않습니다(production 단일 운영). 별도 검증 환경이 필요해질 때 사용하는 배포 옵션입니다.

운영 서버와 같은 호스트에 두 번째 systemd user service로 staging(beta) backend를 띄웁니다(nginx/도메인 없이 포트 직접 노출, 베타 테스트용).

```bash
DEPLOY_ENV=staging ./scripts/baseball-live-kr.sh deploy-backend
```

- `DEPLOY_ENV`는 `production`(기본값, 생략 시 기존 동작과 동일) 또는 `staging`만 허용합니다.
- staging 기본값: `SERVICE_NAME=baseball-live-kr-backend-staging`, `PORT=17362`, `REMOTE_DIR`는 운영 기본 경로 뒤에 `-staging` 접미사. `HEALTH_URL`은 PORT에서 파생됩니다.
- 접속 정보는 git-ignored 로컬 파일 `.connect/backend-deploy-staging.env`에 두고, 저장소에는 실제 값을 기록하지 않습니다(`SSH_TARGET` 필수, 나머지는 선택 재정의). 파일 템플릿이 이미 준비되어 있습니다.
- `NODE_ENV`는 기본 `production`이며, 환경변수로 재정의하면 systemd 유닛에 그대로 반영됩니다.
- 명령 구성만 먼저 확인:

```bash
DRY_RUN=1 DEPLOY_ENV=staging ./scripts/baseball-live-kr.sh deploy-backend
```

- 배포 후 방화벽에서 해당 포트를 허용해야 외부(베타 앱)에서 접속할 수 있고, 앱 쪽에서는 `BASEBALL_LIVE_KR_STAGING_BASE_URL=http://<staging-host>:<port>`로 주입합니다.

GitHub Release를 기준으로 원격 backend 서버가 자동 배포하게 하려면 release asset workflow와 원격 polling timer를 같이 사용한다.

흐름:

1. `Release` workflow를 GitHub에서 승인한다.
2. workflow가 `baseball-live-kr-backend-server.tar.gz`를 포함한 release를 공개한다.
3. 원격 서버의 `systemd --user` timer가 GitHub latest release를 확인한다.
4. 새 tag가 있으면 asset을 내려받아 `current` symlink를 바꾸고 `baseball-live-kr-backend.service`를 재시작한다.
5. `HEALTH_URL`이 새 버전 번호로 응답하면 해당 tag를 배포 완료로 기록한다.
6. 응답하지 않으면 이전 release로 되돌리고 `.failed-release`에 기록해 같은 파일을 다시 설치하지 않는다. 다시 시도하려면 이 파일을 지운다.

수동 배포(`deploy-backend`)도 같은 `releases/`, `current`, service 설정을 쓴다. 다음 release가 나오면 updater가 수동 배포를 대체한다.

기록 DB는 release 폴더 밖인 `<설치 폴더>/data/baseball-live-kr.sqlite`에 있다.

- 이 경로에 DB가 없으면 첫 시작 때 가장 최근에 쓴 이전 release의 `.data` DB를 한 번 복사한다. 원본은 그대로 둔다.
- 새 버전이 처음 시작할 때 `data/backups/`에 백업하고 최근 3개만 남긴다. KBO 원본 응답(`raw_sources`)은 백업과 복사에서 뺀다.
- 서버에서 script를 직접 실행할 때는 `BASEBALL_LIVE_KR_DB_PATH`를 이 경로로 지정한다.

backend는 기본으로 `127.0.0.1`에서만 연결을 받는다. 다른 기기에서 직접 접속해야 하는 개발 환경에서는 `HOST=0.0.0.0`을 지정한다. 비밀 값은 서버의 `~/.config/baseball-live-kr/<service 이름>.env`에 두면 재배포해도 유지된다.

이 구조로 바꾸려면 `install-backend-release-updater`와 nginx 설정 배포를 한 번씩 다시 실행해야 한다. 다시 실행하기 전에도 새 release의 DB 위치는 바뀌지만, 되돌리기, `127.0.0.1` 제한, 요청 횟수 제한은 적용되지 않는다.

원격 서버 사전 요구사항:

```bash
node --version
npm --version
jq --version
curl --version
systemctl --user status
```

로컬에서 release용 backend archive만 만들기:

```bash
./scripts/baseball-live-kr.sh package-backend-release
```

원격 서버에 GitHub Release polling updater 설치:

```bash
SSH_TARGET=user@backend.example.com \
GITHUB_REPOSITORY=owner/baseball-live-kr \
REMOTE_INSTALL_ROOT=/home/suhohan/baseball-live-kr-backend \
PORT=17361 \
./scripts/baseball-live-kr.sh install-backend-release-updater
```

설치될 원격 파일:

```text
~/.local/bin/baseball-live-kr-backend-release-update
~/.local/bin/baseball-live-kr-backend-install-release
~/.config/baseball-live-kr/backend-release.env
~/.config/systemd/user/baseball-live-kr-backend.service
~/.config/systemd/user/baseball-live-kr-backend-release-update.service
~/.config/systemd/user/baseball-live-kr-backend-release-update.timer
```

저장소가 private이면 원격 서버의 `~/.config/baseball-live-kr/backend-release.env`에 GitHub contents read 권한 토큰을 추가한다.

```bash
GITHUB_TOKEN=...
```

timer 상태와 로그:

```bash
systemctl --user status baseball-live-kr-backend-release-update.timer
systemctl --user start baseball-live-kr-backend-release-update.service
journalctl --user -u baseball-live-kr-backend-release-update.service -u baseball-live-kr-backend.service -f
```

Production API 도메인을 backend로 연결하는 nginx proxy 설치:

```bash
sudo certbot certonly --nginx -d api.baseball-live.kro.kr

DOMAIN=api.baseball-live.kro.kr \
BACKEND_URL=http://127.0.0.1:17361 \
CERT_NAME=api.baseball-live.kro.kr \
./scripts/install-nginx-proxy.sh
```

로컬에서 원격 서버로 설정만 배포:

```bash
SSH_TARGET=user@backend.example.com \
DOMAIN=api.baseball-live.kro.kr \
BACKEND_URL=http://127.0.0.1:17361 \
CERT_NAME=api.baseball-live.kro.kr \
./scripts/deploy-nginx-proxy.sh
```

설치 후 확인:

```bash
curl -fsS https://api.baseball-live.kro.kr/v1/health
```

0.1.0 배포 준비 계획:

- 새 버전이 올라왔는지 앱에서 확인할 수 있게 하기
- 첫 배포 버전을 `0.1.0`으로 정리하기
- 버전별로 무엇이 좋아졌는지 기록하기
- macOS에서 내려받아 실행할 수 있는 파일 묶음 준비하기
- 정식 배포에 필요한 서명과 보안 확인은 다음 단계로 분리하기

## 참고 문서

- `CONTEXT/README.md`
- `CONTEXT/xcode-project-structure.md`
- `CONTEXT/forward-development-roadmap.md`
- `CONTEXT/backend-spike-results.md`
- `CONTEXT/production-backend-strategy.md`
- `CONTEXT/kbo-data-quality-regression-plan.md`
- `CONTEXT/kbo-data-validation-checklist.md`
- `CONTEXT/kbo-source-data-collection.md`
- `CONTEXT/app-productization-roadmap.md`
