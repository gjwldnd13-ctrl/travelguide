# 홈 지도 → 다음 화면: 권역과 출발 좌표 꺼내 쓰기

홈(메인 지도)은 B 담당입니다. 사용자가 홈에서 권역을 고르고 "OO 여행 코스 만들기"를 누르면, 고른 권역과 출발 좌표를 다음 화면(Home.storyboard의 `themes`)으로 넘깁니다. 이 문서는 C(지도·경로 표시), D(날씨·추천), E(코스·경로)가 그 값을 읽는 방법을 정리합니다.

## 넘기는 값: `TripStart`

파일: `TravelGuide/TravelGuide/Models/TripStart.swift`

| 필드 | 타입 | 의미 |
| --- | --- | --- |
| `region` | `TravelRegion` | 고른 권역. `region.code`로 권역 코드 문자열을 얻습니다. |
| `coordinate` | `CLLocationCoordinate2D` | 출발 좌표. GPS로 정했으면 실제 현재 위치, 직접 골랐으면 권역 중심 좌표입니다. |
| `source` | `TripStart.Source` | `.gps`: GPS로 찾은 권역 그대로 진행. `.manual`: 버튼으로 직접 고름(권한 거부, 위치 실패, 제주 밖 포함). |

## 읽는 방법

### 1. 어디서나 읽기 (지금 바로 사용 가능)

```swift
if let start = TripStartStore.current {
    let regionCode = start.region.code      // 예: "west"
    let origin = start.coordinate           // 출발 좌표
    let fromGPS = start.source == .gps
}
```

- `TripStartStore.current`는 이번 실행에서 마지막으로 "코스 만들기"를 누른 값입니다. 아직 누르지 않았으면 `nil`입니다.
- 값이 바뀌면 `TripStartStore.didChangeNotification` 알림이 갑니다. 알림의 `object`가 새 `TripStart`입니다.
- `TripStartStore.lastRegion`은 UserDefaults(`home.lastRegionCode`)에 저장된 마지막 권역입니다. 앱을 다시 켜도 남아 있고, 좌표 없이 권역만 필요할 때 씁니다.

### 2. 화면이 직접 받기 (각 화면이 전용 클래스를 갖게 되면)

홈 다음 화면이 `TripStartReceiving`을 채택하면, 홈이 화면을 띄우기 직전에 값을 넣어 줍니다.

```swift
final class ThemesViewController: UIViewController, TripStartReceiving {
    var tripStart: TripStart?
}
```

지금 `themes` 화면은 공용 `ViewController` 클래스라 이 방식으로는 받지 못합니다. 그동안은 1번 방법을 씁니다. 홈은 `themes` 화면 제목만 "애월/한림 여행코스 만들기"처럼 바꿔 줍니다.

## 권역 정의: `TravelRegion`

파일: `TravelGuide/TravelGuide/Models/TravelRegion.swift`

| 코드(`code`) | 버튼 이름 | 지명(`placeName`) | 중심 좌표(`center`, 대략값) |
| --- | --- | --- | --- |
| `all` | 제주전역 | 제주 전역 | 33.38, 126.55 |
| `west` | 서부 | 애월/한림 | 33.46, 126.33 |
| `north` | 북부 | 제주시/공항 | 33.50, 126.53 |
| `east` | 동부 | 성산/구좌 | 33.46, 126.92 |
| `south` | 남부 | 서귀포/중문 | 33.25, 126.56 |
| `hallasan` | 한라산 | 한라산 | 33.36, 126.53 |

- 코드 문자열을 enum으로 되돌릴 때는 `TravelRegion(rawValue: code)`를 씁니다.
- `TravelRegion.nearest(to:)`는 좌표에서 중심이 가장 가까운 권역을 돌려줍니다. "제주 전역"은 후보에서 빼며, 제주 범위(위도 33.10–33.60, 경도 126.10–127.00) 밖이면 `nil`입니다.
- `region == .all`이면 특정 권역을 고르지 않은 상태입니다. 이때 좌표는 섬 중앙(제주 전역 중심)이므로 추천·코스는 섬 전체를 대상으로 하면 됩니다.

### 권역 코드는 임시입니다

`Place.region`(F 담당, [장소 모델](place-model.md))의 권역 코드 목록은 아직 문서에 없고, 예시는 `seogwipoCity` 하나뿐입니다. 이 값은 행정구역(시) 단위로 보여 위의 6개 권역과 1:1로 맞지 않습니다. 예를 들어 성산은 서귀포시이고 애월·한림·구좌는 제주시입니다. 그래서 위 코드는 홈에서 쓰는 **임시 코드**입니다. F가 권역 코드를 확정하면 `TravelRegion`의 값이나 `Place.region`과의 대응표를 맞춥니다.

## 예시

- 애월에서 GPS 허용: `region = .west`, `coordinate =` 실제 현재 위치, `source = .gps`
- 위치 권한 거부 후 "남부" 선택: `region = .south`, `coordinate = 33.25, 126.56`, `source = .manual`
- GPS로 동부를 찾았지만 사용자가 "북부"로 바꿈: `region = .north`, `coordinate =` 북부 중심, `source = .manual`
