# 장소 모델

`Place`는 지도, 장소 추천, 여행 코스에서 공통으로 쓰는 장소 정보입니다. `Codable`로 JSON을 읽고 쓸 수 있으며, `Identifiable`의 `id`로 장소를 식별합니다. `Equatable`로 두 장소 데이터의 필드 값을 비교할 수 있습니다.

`PlaceExport`는 내보내기 파일을 읽을 때 사용합니다. 파일의 `places`는 문서 배열이고, 각 문서는 `documentId`와 장소 정보인 `fields`를 담습니다. 앱 화면에서 사용하는 `Place`는 이 `fields`에 해당합니다.

## 장소 필드

| 필드 | Swift 타입 | 의미 |
| --- | --- | --- |
| `id` | `String` | 장소의 고유 ID입니다. |
| `name`, `address` | `String` | 장소 이름과 주소입니다. |
| `phoneNumber` | `String?` | 원본에 기록된 연락처입니다. |
| `category`, `region` | `String` | 장소 분류와 권역 코드입니다. 예를 들어 `restaurant`, `seogwipoCity`입니다. |
| `latitude`, `longitude` | `Double` | 지도에 표시할 위도와 경도입니다. |
| `isIndoor` | `Bool?` | `true`는 실내, `false`는 실외, `nil`은 분류 정보가 없음을 뜻합니다. |
| `moodTags` | `[String]` | 추천에 참고하는 장소 태그입니다. 예를 들어 `localFood`입니다. |
| `expectedVisitMinutes` | `Int64?` | 장소에 머무는 예상 시간입니다. 단위는 분입니다. |
| `openingHours` | `Place.OpeningHours` | 운영시간의 확인 상태와 운영 구간, 메모입니다. |
| `recommendedTimeSlots` | `[String]` | 원본에 등록된 추천 시간대 코드입니다. 예를 들어 `morning`, `sunset`입니다. |
| `sourceURL`, `detailsSourceURL` | `String`, `String?` | 장소 정보의 출처 주소와 상세 정보의 출처 주소입니다. |
| `verifiedAt` | `String` | 자료를 확인한 날짜입니다. 원본의 `YYYY-MM-DD` 형식을 유지합니다. |

`?`가 붙은 옵셔널 필드는 원본에 값이 없으면 `nil`로 읽습니다. 예를 들어 `isIndoor`가 `nil`이면 실내·실외 분류가 확인되지 않은 장소입니다. `moodTags`나 `recommendedTimeSlots`가 빈 배열이면 원본에 등록된 항목이 없다는 뜻입니다.

## 운영시간

| 필드 | Swift 타입 | 의미 |
| --- | --- | --- |
| `status` | `String` | 운영시간의 확인 상태입니다. 현재 파일에는 `weekly`와 `unknown`이 있습니다. |
| `intervals` | `[Place.OpeningHours.Interval]` | 요일별 운영 구간 목록입니다. |
| `note` | `String?` | 정기 휴무나 운영시간 확인 안내를 담는 메모입니다. |

각 운영 구간은 `weekdays`(`String` 배열), `opensAt`, `closesAt`을 가집니다. 요일은 `mon`, `tue` 같은 코드이며, 시작과 마감 시각은 `09:00`, `18:00`과 같은 문자열입니다. `intervals`가 비어 있으면 운영시간 정보가 등록되지 않은 상태이므로 휴무 여부는 추정할 수 없습니다.

## 파일 읽기

```swift
import Foundation

func loadPlaces(from fileURL: URL) throws -> [Place] {
    let data = try Data(contentsOf: fileURL)
    let export = try JSONDecoder().decode(PlaceExport.self, from: data)
    return export.places.map(\.fields)
}
```

`documentCount`는 원본에 기록된 문서 수입니다. 확인에 사용한 내보내기 파일에서는 2,276건 모두 읽혔고, 각 문서의 `documentId`는 `fields.id`와 일치했습니다. `facilityType`, `petPolicy`처럼 `Place`에 정의되지 않은 필드는 읽을 때 건너뜁니다. `Place`를 다시 JSON으로 만들면 모델에 정의된 필드가 기록됩니다.
