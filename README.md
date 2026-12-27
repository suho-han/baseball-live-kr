# Baseball LIVE KR

<p align="center">
  <img src="images/logo-concepts/baseball-live-kr-logo-scorecard-korean-baseball-no-bg-symbols.png" alt="Baseball LIVE KR 앱 로고" width="160">
</p>

<p align="center">
  <b>한국어</b> · <a href="README.en.md">English</a>
</p>

Baseball LIVE KR은 야구 중계를 계속 켜두지 않아도 지금 경기가 어떻게 흘러가는지 확인할 수 있는 앱입니다. 위젯, 라이브 액티비티, 메뉴바처럼 늘 보이는 자리에 오늘의 KBO 경기 실황을 띄워, 점수 변화와 응원팀의 흐름을 앱을 열지 않고도 바로 확인하는 것을 목표로 합니다.

현재는 macOS에서 메뉴바와 작은 창으로 경기 상황을 확인하는 경험을 먼저 다듬고 있습니다. 위젯과 라이브 액티비티를 포함한 iOS(iPhone) 버전은 이후 확장할 예정입니다.

## 지금 볼 수 있는 것

macOS용 0.1.2 버전 기준입니다. 아래 화면은 테스트용 샘플 경기로 찍었습니다.

### 편하게 경기 보기

- 메뉴바에서 응원팀 경기 점수를 바로 확인 (응원팀 경기가 없으면 진행 중인 다른 경기)
- 메뉴바 점수를 누르면 이닝, 볼카운트, 주자 상황까지 요약해서 확인
- 응원팀을 고르면 메인 화면과 메뉴바에서 응원팀 경기를 먼저 표시

메뉴바에서 경기 확인:

<img src="images/releases/0.1.2/menubar-score.jpg" alt="Baseball LIVE KR 메뉴바 점수와 경기 요약" width="360">

### 경기 확인

- 오늘 열리는 KBO 경기 목록과 경기별 점수 확인
- 진행 중 경기의 현재 상황과 이닝별 점수 확인
- 경기가 열리는 구장 그림 위에서 투수, 타자, 주자 확인
- 타석별 결과를 최근 플레이에서 이닝별로 확인

macOS 앱 메인 화면:

<img src="images/releases/0.1.2/main.jpg" alt="Baseball LIVE KR 메인 화면" width="720">

경기 상세 화면:

<img src="images/releases/0.1.2/live-ballpark.jpg" alt="Baseball LIVE KR 라이브 경기장 화면" width="720">

### 기록 보기

- 팀 순위, 승률, 승차, 최근 10경기 확인
- 예정 경기의 선발 투수 기록 확인

## 앱 여는 법

GitHub Releases의 [Baseball LIVE KR 0.1.2](https://github.com/suho-han/baseball-live-kr/releases/tag/v0.1.2)에서 `BaseballLiveKR-0.1.2-macOS.dmg`를 내려받습니다. macOS 15 이상이 필요합니다.

1. `.dmg` 파일을 열고, 왼쪽의 큰 `BaseballLiveKR.app` 아이콘을 오른쪽 `Applications` 폴더로 드래그합니다.
2. `Applications`에서 `BaseballLiveKR.app`을 엽니다.
3. 0.1.2 DMG를 처음 열 때는 "Apple에서 'BaseballLiveKR'에 멀웨어가 없음을 확인할 수 없습니다" 보안 경고가 나옵니다. 아직 Apple 공증(notarization)을 거치지 않은 ad-hoc 서명 빌드라서 나오는 안내입니다.
   1. 경고 창에서 `완료`를 누릅니다. (`휴지통으로 이동`은 누르지 않습니다.)

      <img src="images/error.png" alt="Baseball LIVE KR 열면 에러" width="360">

   2. `시스템 설정` > `개인정보 보호 및 보안`을 열고 아래 `보안` 항목에서 `그래도 열기`를 누릅니다. Apple 안내 기준으로 이 버튼은 차단된 실행 시도 후 약 1시간 동안 표시됩니다.

      <img src="images/settings.png" alt="Baseball LIVE KR 세팅 화면" width="360">

   3. 재확인 창에서 다시 `그래도 열기`를 누르고 관리자 암호 또는 Touch ID로 인증합니다.

   터미널이 편하다면 아래 한 줄로 같은 결과를 얻을 수 있습니다.

   ```bash
   xattr -d com.apple.quarantine /Applications/BaseballLiveKR.app
   ```

4. 메뉴바에서 Baseball LIVE KR 아이콘을 눌러 오늘 경기를 확인합니다.

0.1.1 이상을 쓰고 있다면 앱의 `설정` > `업데이트`에서 새 버전을 확인하고 설치할 수 있습니다. 0.1.0에는 이 기능이 없으므로 위 순서대로 새로 설치합니다.

다운로드 파일을 확인하려면 같은 릴리즈에 있는 `BaseballLiveKR-0.1.2-macOS.dmg.sha256` 파일을 함께 내려받아 아래처럼 비교합니다.

```bash
shasum -a 256 BaseballLiveKR-0.1.2-macOS.dmg
cat BaseballLiveKR-0.1.2-macOS.dmg.sha256
```

## 개발 및 검증

자세한 개발, 검증, 배포 준비 명령은 `docs/dev.md`에 모았습니다.

## 추후 계획

- 선수 검색과 시즌 기록 보기
- macOS 앱을 더 쉽게 내려받고 실행할 수 있도록 배포 과정 정리하기
- iPhone에서 오늘 경기와 관심 경기를 빠르게 보는 화면 만들기
- 위젯과 라이브 액티비티로 경기 흐름을 바로 확인하기
- 실제 경기 중에도 점수와 기록이 안정적으로 보이도록 데이터 품질 높이기
- 응원팀 중심으로 더 빠르게 경기 상황을 볼 수 있는 개인화 개선하기
