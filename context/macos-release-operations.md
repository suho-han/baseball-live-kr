# macOS Release And Remote Test Operations

작성일: 2026-06-17
Updated: 2026-12-27

## 1. 목적

Xcode 없이 `BaseballLiveKRmacOS` 앱과 packaged backend companion을 앱 형태로 반복 테스트하기 위한 절차를 고정한다.

## 2. Local Build

macOS app build:

```bash
xcodebuild -project BaseballLiveKR.xcodeproj \
  -scheme BaseballLiveKRmacOS \
  -destination 'platform=macOS' \
  -derivedDataPath .xcode/DerivedData \
  build
```

backend 검증:

```bash
cd backend-spike
npm run typecheck
npm test
npm run build
```

## 3. Runtime Packaging

Mac mini 전송용 runtime archive 생성:

```bash
./scripts/package-macmini-runtime.sh
```

생성물:

```text
.build/transfer/baseball-live-kr-macmini-runtime.tar.gz
```

archive 포함 항목:

- `.xcode/DerivedData/Build/Products/Debug/BaseballLiveKR.app`
- `.build/baseball-live-kr-backend-macos`
- `scripts/run-macos-app-with-packaged-backend.sh`

사용자 배포용 DMG 생성:

```bash
./scripts/package-macos-dmg.sh
```

생성물:

```text
.build/transfer/BaseballLiveKR-<version>-macOS.dmg
.build/transfer/BaseballLiveKR-<version>-macOS.dmg.sha256
.build/transfer/appcast.xml
```

`appcast.xml`은 `scripts/package-macos-dmg.sh`가 Sparkle `sign_update`로 DMG를 EdDSA 서명하면서 생성한다. DMG 버전은 패키징되는 앱 Info.plist에서 자동으로 읽는다. 앱은 `SUFeedURL`로 `releases/latest/download/appcast.xml`을 바라보므로 릴리즈마다 새 appcast를 같은 이름으로 업로드하면 된다. Sparkle EdDSA 사설키는 keychain과 GitHub `release` environment secret에만 둔다.

DMG 포함 항목:

- `BaseballLiveKR.app`
- `/Applications` symlink
- `.background/dmg-background.png` Finder 화살표 이미지

DMG Finder 레이아웃 기준:

- 왼쪽 `BaseballLiveKR.app`, 오른쪽 `Applications`, 중앙 오른쪽 화살표
- 배경색/그림자 없이 투명 PNG 위 단색 굵은 화살표와 128pt 아이콘 크기
- 같은 볼륨명이 이미 마운트된 상태에서도 `hdiutil attach`가 반환한 실제 mount path의 볼륨명에 레이아웃을 기록

사용자 설치 흐름:

1. DMG를 연다.
2. 왼쪽의 큰 `BaseballLiveKR.app` 아이콘을 오른쪽의 `Applications` 폴더로 드래그한다.
3. `Applications`에서 앱을 연다.
4. notarization 전 빌드에서는 첫 실행 시 Gatekeeper 경고가 나온다. 경고 창에서 `완료`를 누르고 `시스템 설정` > `개인정보 보호 및 보안` > `보안`에서 `그래도 열기`를 선택한 뒤 재확인 창에서 다시 `그래도 열기`를 누르고 관리자 인증을 한다. 터미널 대안: `xattr -d com.apple.quarantine /Applications/BaseballLiveKR.app`

## 4. Local App + Backend 실행

```bash
PORT=3000 ./scripts/run-macos-app-with-packaged-backend.sh
```

강제 재시작:

```bash
FORCE_RESTART=1 PORT=3000 ./scripts/run-macos-app-with-packaged-backend.sh
```

live fixture 실행:

```bash
NODE_ENV=development KBO_USE_TEST_LIVE_GAME=1 FORCE_RESTART=1 PORT=3000 ./scripts/run-macos-app-with-packaged-backend.sh
```

## 5. Remote Mac Mini Smoke

runtime archive를 Mac mini에 업로드하고 backend health smoke를 실행:

```bash
SSH_TARGET=user@macmini.local \
REMOTE_DIR=/Users/suhohan/Projects/baseball-live-kr \
PORT=3019 \
./scripts/deploy-macmini-runtime.sh
```

원격 실행:

```bash
cd /Users/suhohan/Projects/baseball-live-kr
PORT=3000 ./scripts/run-macos-app-with-packaged-backend.sh
```

## 6. Remote Backend Server Deploy

backend만 원격 서버에 올리고 `systemd --user` service로 자동 시작/재시작한다:

```bash
SSH_TARGET=user@backend.example.com \
REMOTE_DIR=/home/suhohan/baseball-live-kr-backend \
PORT=17361 \
./scripts/baseball-live-kr.sh deploy-backend
```

운영 접속 주의:
- Production backend 서버는 공개 IP 직접 SSH보다 Tailscale 경로를 우선 사용한다.
- 실제 Tailnet host, SSH port, remote dir, health URL 값은 tracked 문서에 쓰지 않고 local-only `.connect/backend-deploy.env`에 둔다.
- 복구/배포를 재시도하기 전에 `.connect/backend-deploy.env`의 `SSH_TARGET`이 Tailscale host를 가리키는지 확인한다.
- 인스턴스 reboot 후 user service가 SSH 세션 종료와 함께 내려가면 `sudo loginctl enable-linger ubuntu`를 적용하고 `systemctl --user enable --now baseball-live-kr-backend.service`로 상주시킨다.

배포 루틴:

- `backend-spike` 의존성이 없거나 오래됐으면 `npm ci` 실행
- `npm run build`로 `dist` 생성
- `dist`, `package.json`, `package-lock.json`, `run-backend.command`를 archive로 묶음
- 원격 서버의 `releases/manual-<시각>`에 풀고 `npm ci --omit=dev` 실행
- `~/.config/systemd/user/baseball-live-kr-backend.service` 설치
- `current` symlink를 바꾸고 service restart 후 `http://127.0.0.1:17361/v1/health`가 새 버전으로 응답하는지 확인. 실패하면 이전 release로 되돌림

원격 서버에서 상태 확인:

```bash
systemctl --user status baseball-live-kr-backend.service
journalctl --user -u baseball-live-kr-backend.service -f
```

명령만 확인하는 dry run:

```bash
DRY_RUN=1 ./scripts/deploy-remote-backend.sh
```

GitHub Release 기반 자동 배포:

- `.github/workflows/release.yml`이 `backend-spike`를 typecheck/test/package하고, 승인 뒤 `baseball-live-kr-backend-server.tar.gz` asset을 앱 파일과 함께 공개한다(8절). 이미 공개한 release의 asset은 바꾸지 않는다. backend만 고칠 때도 PATCH 버전을 올려 새로 릴리즈한다.
- `scripts/install-backend-release-updater.sh`는 원격 서버에 `systemd --user` timer와 updater script를 설치한다.
- updater는 GitHub latest release API에서 동일 asset 이름을 찾고, 새 tag면 `scripts/backend-install-release.sh`로 설치한다. 실패하면 이전 release로 되돌리고 같은 asset은 다시 시도하지 않는다.
- private repository에서는 원격 `~/.config/baseball-live-kr/backend-release.env`에 contents read 권한의 `GITHUB_TOKEN`을 직접 둔다. 토큰 값은 tracked 문서나 repo 파일에 기록하지 않는다.

설치:

```bash
SSH_TARGET=user@backend.example.com \
GITHUB_REPOSITORY=owner/baseball-live-kr \
REMOTE_INSTALL_ROOT=/home/suhohan/baseball-live-kr-backend \
PORT=17361 \
./scripts/baseball-live-kr.sh install-backend-release-updater
```

운영 확인:

```bash
systemctl --user status baseball-live-kr-backend-release-update.timer
systemctl --user start baseball-live-kr-backend-release-update.service
journalctl --user -u baseball-live-kr-backend-release-update.service -u baseball-live-kr-backend.service -f
```

## 7. Signing And Notarization

현재 상태:

- Debug/local 검증은 Xcode `Sign to Run Locally` 기준이다.
- notarization은 아직 release 필수 경로가 아니다.
- 외부 사용자 테스트용 `.dmg`는 `scripts/package-macos-dmg.sh`로 생성한다.
- 기본 DMG 패키징은 스테이징된 앱을 ad-hoc으로 재서명(`codesign --force --sign -`)하고 `codesign --verify --strict --deep`로 검증한다. 서명 seal이 깨진 채 배포되면 사용자 Mac에서 `Open Anyway` 경로가 없는 "손상됨" 오류가 나기 때문이다. ad-hoc 서명이므로 Gatekeeper "확인할 수 없음" 경고 자체는 notarization 전까지 계속 나온다.
- `SIGN_IDENTITY`와 `NOTARY_PROFILE`을 지정하면 같은 패키징 스크립트가 Developer ID 서명, hardened runtime signing option, 앱 번들 zip notarization, 앱 staple/validate, DMG notarization, DMG staple/validate, `spctl` 검증을 수행한다.
- IINA처럼 "인터넷에서 다운로드한 앱이며 Apple이 악성 소프트웨어를 확인했다"는 첫 실행 경고를 얻으려면 Developer ID Application 인증서로 서명한 뒤 app/DMG를 notarize하고 staple한 DMG를 Safari/GitHub Releases 등 quarantine을 보존하는 경로로 배포해야 한다.

Release readiness procedure when Developer ID credentials are available:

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

Credentials required:

- Developer ID Application certificate in the build keychain
- `notarytool` keychain profile named `baseball-live-kr-notary`
- Hardened runtime signing option, applied by `scripts/package-macos-dmg.sh` when `SIGN_IDENTITY` is set

후속 결정:

- Developer ID Application 인증서 사용 여부

Sparkle 자동 업데이트 채널은 채택했다 (2026-10-01):

- macOS 앱에 Sparkle 2.10.0 (SPM, macOS 타깃 전용) 도입. `BaseballLiveKRmacOSApp`이 `SparkleUpdateModel`로 updater를 시작하고, 기존 자체 GitHub API 체커와 커스텀 알림은 macOS에서 제거했다 (iOS는 기존 체커 유지).
- `SUFeedURL`은 `https://github.com/suho-han/baseball-live-kr/releases/latest/download/appcast.xml`, `SUPublicEDKey`는 Info.plist에 기록. 자동 확인 주기는 1시간.
- Sparkle 업데이트는 EdDSA 서명으로 검증되므로 Developer ID/notarization 없이도 설치 후 업데이트는 Gatekeeper를 우회한다. 첫 설치 경고는 notarization 전까지 동일하다.
- CI 릴리즈는 `release` environment secret의 EdDSA 사설키로 DMG를 서명한다. 절차는 8절에 있다.

## 8. Versioning And Release Approval

버전 규칙 (one-click-ai-tools와 같은 0.x 규칙):

- 0.x에서는 `feat`, `fix`, `perf`, 호환성을 깨는 변경 모두 PATCH만 올린다 (`0.1.1` 다음은 `0.1.2`).
- MINOR(`0.2.0`)는 큰 범위의 변경이 있을 때만 사람이 직접 지정한다. 자동으로 올리지 않는다.
- `chore`, `docs`, `refactor`, `test`, `ci` 커밋만 있으면 릴리즈하지 않는다.
- 앱과 backend는 같은 버전을 쓰고, build 번호(`CURRENT_PROJECT_VERSION`)는 릴리즈마다 올린다. Sparkle은 build 번호로 새 버전을 판단한다.

```bash
./scripts/next-version.sh        # 다음 버전 미리보기
./scripts/set-version.sh auto    # PATCH 버전과 build 번호 올리기
./scripts/set-version.sh 0.2.0   # 큰 변경일 때만 직접 지정
```

릴리즈 절차 (`.github/workflows/release.yml`):

1. 버전을 올린 커밋이 `main`에 들어오면 테스트가 자동으로 실행된다. 이미 태그가 있는 버전이면 아무것도 하지 않는다.
2. 테스트가 통과하면 GitHub Actions 실행 화면에서 승인을 기다린다. `Review deployments`에서 `release`를 선택하고 승인해야 진행된다.
3. 승인하면 DMG를 만들어 서명하고, 앱과 backend 파일을 모두 올린 뒤 공개한다.

공개된 최신 릴리즈는 앱 자동 업데이트와 production backend 자동 배포에 바로 쓰인다. 그래서 `gh release create`나 GitHub 화면으로 직접 공개하지 않는다.

GitHub 설정 (Settings > Environments > `release`, 최초 1회):

- Required reviewers: `suho-han`. `Prevent self-review`는 끈다. 켜면 직접 push한 릴리즈를 승인할 수 없다.
- Deployment branches: `main`만 허용한다.
- Environment secret `SPARKLE_PRIVATE_KEY`: `generate_keys -x <파일>`로 내보낸 EdDSA 사설키. 등록한 뒤 파일을 지운다. 승인 전에는 workflow가 읽을 수 없다.

승인자가 설정되어 있지 않으면 workflow는 실패하고 아무것도 공개하지 않는다.

## 9. Pre-release Checklist

- backend `npm run typecheck` 통과
- backend `npm test` 통과
- backend `npm run build` 통과
- `BaseballLiveKRmacOS` xcodebuild 통과
- `./scripts/package-macmini-runtime.sh` 통과
- `./scripts/package-macos-dmg.sh` 통과 (Sparkle EdDSA 서명과 appcast.xml 생성 포함)
- `./scripts/verify-release-assets.sh .xcode/DerivedData/Build/Products .build/macmini-runtime .build/transfer` 통과
- archive 안에 `BaseballLiveKR.app`, packaged backend, run script 포함
- DMG Finder 창에 왼쪽 `BaseballLiveKR.app`, 오른쪽 `/Applications` symlink, 드래그 화살표 배경 이미지 표시
- DMG 내 앱이 `codesign --verify --strict --deep` 통과
- local `PORT=3000 ./scripts/run-macos-app-with-packaged-backend.sh` 실행 가능
- remote `deploy-macmini-runtime.sh` health smoke 통과
- remote `deploy-remote-backend.sh` service restart와 health smoke 통과
- 실제 경기 데이터 또는 live fixture로 메뉴바/메인 화면 확인
- release 후보는 `TeamBrandAssets`, `TeamWordmarks`, `TeamLogos`, logo, wordmark, emblem, mascot, team-ID PNG 파일명을 포함하지 않음
