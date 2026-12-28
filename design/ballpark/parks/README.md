# Park config files

One JSON file per ballpark. Adding a park means adding a file here and running
`design/ballpark/render_parks.py <key>`; no script or app code changes are needed.
Any field left out uses the default in `build_ballpark.py` (`DEFAULT_PARK`), so a file
with only `key`, `name`, `venues`, and `fence.points` already renders.

Angles are degrees from straightaway center field: `-45` is the left-field foul pole,
`0` is center, `45` is the right-field foul pole. Distances and heights are meters.

| Field | Meaning |
|---|---|
| `key` | File name and image name (`ballpark-<key>.jpg`). Lowercase ASCII. |
| `name` | Short Korean name for people reading the file. |
| `venues` | Venue strings the backend sends for this park (e.g. `["고척"]`). The app picks the image by these. |
| `validFrom` / `validUntil` | Optional `yyyyMMdd` game dates (inclusive) when the same venue string means different parks over time. No park uses them now. |
| `fence.points` | `[[angle, distance], ...]` from the left pole to the right pole. At least both poles and center; add the alleys when known. |
| `fence.interpolation` | `curve` (rounded fence) or `straight` (flat wall panels between the points, for angular outfields). |
| `fence.height` | Outfield wall height. |
| `fence.sections` | `[{"from": angle, "to": angle, "height": m}]` for stretches with a different wall height. |
| `foulTerritory` | `atPlate` / `atPole`: width of foul ground beside the lines at the plate and at the pole. `backstop`: plate to backstop. `wallHeight`: foul-side wall height. |
| `turf.type` | `natural` or `artificial`. |
| `turf.mowing` | `checker`, `stripes`, or `none`. |
| `stands.infield` / `stands.outfield` | `lowerDepth`, `lowerRise`: depth and height of the lower deck. `upperDepth`: depth of the upper deck, `0` for none. `outfield.style`: `seats`, `grass`, or `none`. |
| `stands.outfieldSections` | `[{"from": angle, "to": angle, "style": ...}]` for stretches of the outfield with a different style (grass berm, bullpen with no seats). |
| `roof.type` | `open` or `dome`. For a dome also `apexHeight` and `rimHeight`. |
| `board` | Main video board: `angle` (where around the outfield), `width`, `height`, `setback` (distance behind the fence), `base` (height of its bottom edge). |
| `lightTowers` | `true` for tower lighting. |
| `backdrop` | What shows beyond the outfield: `none`, `hills`, or `city`. |
| `sources` | URLs the numbers came from. |
| `approximate` | Plain-language list of values that were not confirmed and are estimates. |

Research priority when filling a file: foul pole and center distances, alley distances,
wall height (and where it changes), dome or open, turf type, whether the outfield has
seats/grass/nothing, where the main board sits, and what is visible beyond the outfield.
Leave out anything unknown rather than guessing, and list it under `approximate` if an
estimate is entered.

The parks are simplified. No team or sponsor logo, ad board, or lettering is modeled.

## 일반형으로 그린 구장

Updated: 2026-12-25

아래 구장은 외야 거리(와 출처가 있는 담장 높이, 잔디 종류)만 실제 값이고, 관중석·좌석 색·담장 색·전광판·조명·주변 풍경은 조사하지 않은 일반형이다. 각 파일의 `approximate`에 같은 내용이 적혀 있다.

- 이전·보조 구장: `jamsil`(앱의 "잠실" 경기에 쓰는 구장), `daegusimin`, `dongdaemun`, `hanbat`, `masan`, `mudeung`, `sungui`, `mokdong`, `gunsan`, `jeju`
- 2군 구장: `bearspark`, `ganghwa`, `goyang`, `gyeongsan`, `hampyeong`, `seosan`, `sangdong`
- `gudeok`은 좌우 폴 거리가 없어 그림을 만들지 않았다(`useGeneric`). 공통 그림 `generic`을 쓴다.
- `jamsil` 외에는 `venues`가 비어 있어 앱에서 아직 선택되지 않는다. 경기 데이터의 구장 표기를 확인한 뒤 채운다.
- 2027년부터 쓸 잠실 주경기장(`jamsilmain`)은 "잠실(임시)"라는 별도 구장으로 앱에 넣어 두었다. KBO가 "잠실"로 보내는 경기는 2027년에도 우선 `jamsil`로 보인다.
- 낮 그림은 `jamsil`만 있다. 나머지는 밤 그림 하나만 렌더링했다.

### 앱에서 빼 둔 구장

Updated: 2026-12-25

`jamsil`을 뺀 위 16곳은 앱에서 선택되지 않으므로 그림을 앱 리소스에서 빼 두었다(약 10MB). 설정 파일은 그대로 있다.

다시 넣는 방법:

1. 해당 `parks/<key>.json`의 `venues`에 경기 데이터의 구장 표기를 넣는다(같은 표기를 쓰는 구장이 있으면 `validFrom`/`validUntil`도).
2. 그림을 되돌린다. 빼 둔 그림이 `design/ballpark/renders/unbundled`에 남아 있으면 `python3 design/ballpark/render_parks.py --bundle <key>`. 이 폴더는 저장소에 올라가지 않으므로, 없으면 `python3 design/ballpark/render_parks.py <key>`로 다시 렌더링한다(구장당 약 4분, 낮 그림까지는 `--day`).
3. 두 명령 모두 `ballparks.json`을 다시 쓴다. Xcode 프로젝트는 `xcodegen generate`로 갱신한다.

빼는 방법은 `python3 design/ballpark/render_parks.py --unbundle <key>`.

## 구장 고유 특징 설정

Updated: 2026-12-26

전광판과 그 구장만의 구조물은 아래 키로 그림. 모두 선택 항목이고, 화면과 간판에는 실제 점수·이름·로고 대신 임의 내용과 색 면만 들어감.

- `board` / `extraBoards[]`
  - `layout`: `video`(색 띠), `lineups`(양옆 빈 라인업 표와 아래 빈 이닝 표), `lineupLeft`, `lineupRight`, `plain`
  - `support`: `legs`(기둥 다리, 기본), `building`(건물이나 벽 위, `buildingColor`·`buildingWidth`·`buildingWindows`), `none`(벽 부착)
  - `sidePanels[]`: 화면 옆 고정 패널(`side` -1 왼쪽·1 오른쪽, `width`, `rows`, `colors`)
  - `underPanels`: 화면 아래 패널 줄(`colors`, `height`)
  - `housing`: `{"type": "diamond"}` 화면 뒤 다각형 외곽(대구)
  - `live`: 앱이 실제 경기 화면을 덧그릴 높이 비율. 화면 위쪽부터 카메라에 보이는 만큼(기본 1.0)이고, 0이면 그림 그대로 둠. 바꾼 뒤 인자 없이 `render_parks.py`를 실행해 `ballparks.json`을 갱신함
  - `liveCorner`: 화면 한쪽 끝만 더 아래까지 보일 때 그 부분(`side`, 폭 비율 `width`, 높이 비율 `live`)
  - `toppers[]`: `sign`, `homeplate`, `arc`, `wave`, `gables`, `battlement`(+`pavilion`), `bridge`, `clock`, `flags`, `rack`
- `battersEye`: 백스크린 크기와 색
- `structures[]`: 광고탑. `color`, `palette`, `panelRows`, `lightRack`
- `towers[]`: 조명탑을 직접 지정(`x`·`y` 또는 `angle`·`distance`, `height`). `head`: `rack`, `round`, `ring`. `twin`(쌍기둥), `poleColor`, `poleWidth`, `base`(지붕 위에 서는 높이), `onRoof`(탑은 그리지 않고 빛만)
- `features[]`: `lighthouse`, `sail`, `pool`, `sculpture`, `trees`, `tents`, `umbrellas`, `banners`, `flags`, `sand`, `block`, `wallBand`, `fountain`. `angle`(중견선 기준)과 `setback`(담장 뒤 거리)으로 놓음

조명탑 위치, 구조물 크기처럼 사진을 보고 정한 값은 각 구장 파일의 `approximate`에 적어 둠.

## 파울 지역, 내야 펜스, 불펜, 나무

Updated: 2026-12-26

- `foulTerritory.profile`: `[[파울라인을 따라 간 거리 m, 파울 지역 폭 m], ...]`. 직선으로 좁아지는 기본 모양 대신 더그아웃 구간, 그라운드 쪽으로 튀어나온 좌석, 폴까지의 좁은 구간처럼 꺾이는 벽을 만든다. `left` / `right`로 한쪽만 따로 줄 수 있다.
- `foulTerritory.backstop`: 홈플레이트에서 백스톱까지. `wallHeight`: 내야 쪽 펜스 높이.
- `foulTerritory.net`: `{"height": 8, "until": 36}` 내야 보호 그물(기둥과 위쪽 줄, 옅은 망). 높이 자료가 있는 구장에만 넣는다.
- `foulTerritory.bullpens`: `[{"side": 1, "from": 38, "to": 56, "width": 5}]` 파울 지역 안의 불펜. `side`는 -1이 3루, 1이 1루.
- `turf.infield`: `"skin"`(기본, 흙 내야) 또는 `"cutouts"`(인조잔디 내야에 마운드와 각 루 주변만 흙).
- `features`의 `trees`에 `shape`: `"round"`(활엽수), `"pine"`(줄기가 드러난 소나무), `"column"`(좁은 상록수, 백스크린 대신 심은 나무 줄).
- 수치를 찾지 못한 값은 추정으로 두고 구장 파일의 `approximate`에 어디가 추정인지 적는다. 울산의 파울 지역은 OpenStreetMap 그라운드 외곽선에 담장 거리를 맞춰 계산했다.
