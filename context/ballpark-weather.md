# 구장 날씨

라이브 경기장 하늘을 그리기 위한 값이다. KBO 원천이 아니므로 `official-source-field-inventory.md`의 필드 기준과는 따로 관리한다.

## 응답 형식

`/games/today`, `/games/:gameId`와 각각의 `/v1` 경로에서 경기마다 `weather`를 내려준다.

```json
"weather": {
  "ballpark": "daejeon",
  "condition": "rain",
  "daylight": "sunset",
  "observedAt": "2026-06-13T10:30:00.000Z",
  "attribution": {
    "text": "Weather data by Open-Meteo.com",
    "url": "https://open-meteo.com/"
  }
}
```

- `ballpark`: 구장 그림 설정 `ballparks/<key>.json`과 같은 키
- `condition`: `clear`(맑음), `partlyCloudy`(구름 많음), `cloudy`(흐림, 안개 포함), `rain`(비, 뇌우 포함), `snow`(눈)
- `daylight`: `day`, `sunset`(일몰 30분 전부터 30분 후까지), `night`
- `observedAt`: 날씨 값의 기준 시각(UTC)
- `weather`가 `null`이거나 없으면 앱은 기본 하늘을 쓴다. 고척(돔), 좌표가 없는 구장, 조회 실패, 경기 시간대 밖이 여기에 해당한다.
- 앱(`GameWeather`)은 모르는 값이 오면 `nil`로 처리하므로 값이 늘어도 이전 앱이 깨지지 않는다.

## 갱신 규칙

- 경기 시작 3시간 전부터 시작 6시간 후까지만 조회한다.
- 앱 요청이 들어왔을 때 15분이 지난 구장만 뒤에서 한 번에 조회한다. 응답은 날씨를 기다리지 않으므로 첫 응답은 `null`이고 다음 응답부터 값이 들어간다.
- 실패하면 3분 뒤에 다시 시도한다. 마지막 성공 후 45분이 지나면 값을 비운다.
- 값은 서버 메모리에만 둔다. DB와 경기 snapshot에는 저장하지 않는다.
- `daylight`는 응답할 때마다 구장 좌표의 일출과 일몰로 계산한다.

## 소스 비교 (2026-12-25 확인)

| | Open-Meteo | 기상청 단기예보 조회서비스 | MET Norway |
| --- | --- | --- | --- |
| 비용 | 무료(비상업용) | 무료 | 무료 |
| API 키 | 없음 | 필요(활용신청, 자동승인) | 없음(식별용 User-Agent 필요) |
| 한도 | 하루 10,000회 | 개발계정 하루 10,000회 | 앱당 초당 20회 |
| 출처 표시 | 날씨를 보여 주는 곳 옆에 링크 | 필요(공공저작물 제1유형) | 필요(CC BY 4.0) |
| 한국 값의 성격 | 전 지구 예보 모델 값 | 예보 구역 대표 AWS의 관측값 | 예보 모델 값 |

- Open-Meteo의 한국 전용 모델은 2026-03-31부터 갱신이 멈춰 있어 전 지구 모델로 계산한 값이 온다. 지역 소나기는 틀릴 수 있다.
- Open-Meteo 무료 이용은 비상업용만 허용한다. 구독이나 광고를 넣으면 유료 요금제나 다른 소스로 바꿔야 한다.
- 출처: <https://open-meteo.com/en/terms>, <https://open-meteo.com/en/licence>, <https://open-meteo.com/en/docs/kma-api>, <https://www.data.go.kr/data/15084084/openapi.do>, <https://api.met.no/doc/TermsOfService>

## 구장 좌표

`backend-spike/src/data/ballparkLocations.ts`에 좌표와 구장별 출처를 함께 둔다. 1군 구장 9곳과 포항, 울산, 청주를 넣었다.
