/// 지도, 추천, 코스 화면에서 공통으로 사용하는 장소 정보입니다.
/// JSON 키는 내보내기 문서의 `fields`에 있는 이름과 일치합니다.
struct Place: Codable, Equatable, Identifiable {
    /// 장소를 식별하는 원본 데이터의 고유 ID입니다.
    let id: String
    let name: String
    let address: String
    let phoneNumber: String?

    let category: String
    let region: String
    let latitude: Double
    let longitude: Double
    /// `true`는 실내, `false`는 실외, `nil`은 분류 정보가 없음을 뜻합니다.
    let isIndoor: Bool?

    let moodTags: [String]
    /// 장소에 머무는 예상 시간(분)입니다. 원본에 값이 없으면 `nil`입니다.
    let expectedVisitMinutes: Int64?
    let openingHours: OpeningHours
    /// 원본의 추천 시간대 코드입니다. 예를 들어 `morning`이나 `sunset`입니다.
    let recommendedTimeSlots: [String]

    let sourceURL: String
    let detailsSourceURL: String?
    /// 자료를 확인한 날짜를 `YYYY-MM-DD` 문자열로 보관합니다.
    let verifiedAt: String

    /// 운영시간의 확인 상태와 주간 일정, 확인 시 참고할 메모입니다.
    struct OpeningHours: Codable, Equatable {
        let status: String
        /// 일정이 비어 있으면 원본에 등록된 운영 구간이 없습니다.
        let intervals: [Interval]
        let note: String?

        /// 지정된 요일에 적용되는 한 구간입니다. 시각은 원본의 `HH:mm` 문자열입니다.
        struct Interval: Codable, Equatable {
            let weekdays: [String]
            let opensAt: String
            let closesAt: String
        }
    }
}
