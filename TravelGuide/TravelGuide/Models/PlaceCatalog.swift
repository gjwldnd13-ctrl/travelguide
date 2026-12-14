import Foundation

/// 배포 원본을 한 번만 읽고, 목록과 저장소가 같은 ID로 장소를 찾게 한다.
struct PlaceCatalog {
    static let shared: PlaceCatalog = {
        do {
            guard let url = Bundle.main.url(forResource: "places", withExtension: "json") else {
                throw CocoaError(.fileNoSuchFile)
            }
            return try PlaceCatalog(data: Data(contentsOf: url))
        } catch {
            print("장소 데이터 읽기 실패", error)
            return PlaceCatalog()
        }
    }()

    let places: [Place]
    let byID: [String: Place]

    private init() {
        places = []
        byID = [:]
    }

    init(data: Data) throws {
        let export = try JSONDecoder().decode(PlaceExport.self, from: data)
        guard export.documentCount == export.places.count, !export.places.isEmpty else {
            throw CocoaError(.fileReadCorruptFile)
        }
        var index: [String: Place] = [:]
        for document in export.places {
            let place = document.fields
            guard document.documentId == place.id, !place.id.isEmpty, index[place.id] == nil else {
                throw CocoaError(.fileReadCorruptFile)
            }
            index[place.id] = place
        }
        byID = index
        places = export.places.map(\.fields).sorted { $0.displayOrder < $1.displayOrder }
    }

    func resolve(_ ids: [String]) -> [Place] {
        ids.compactMap { byID[$0] }
    }
}

extension Place {
    fileprivate var displayOrder: Int {
        if moodTags.contains("지역 맛집") { return 0 }
        if !moodTags.isEmpty { return 1 }
        return ["parking", "gasStation", "publicFacility", "convenienceStore"].contains(category) ? 3 : 2
    }

    var categoryName: String {
        switch category {
        case "convenienceStore": return "편의점"
        case "restaurant": return additionalCategories?.contains("convenienceStore") == true ? "음식점·편의점" : "음식점"
        case "market": return "시장"
        case "cafe": return "카페"
        case "walkingTrail": return "산책로"
        case "park": return "공원"
        case "beach": return "해수욕장"
        case "touristAttraction": return "관광지"
        case "sportsFacility": return "체육시설"
        case "museum": return "박물관·미술관"
        case "lodging": return "숙소"
        case "parking": return "주차장"
        case "gasStation": return "주유소"
        default: return "공공시설"
        }
    }

    var filter: String {
        if area == "central" { return "한라산" }
        switch category {
        case "restaurant", "market": return "맛집·시장"
        case "cafe", "park": return "카페·공원"
        case "walkingTrail", "sportsFacility", "beach": return "산책·액티비티"
        case "museum", "touristAttraction": return "문화·관광"
        case "lodging": return "숙소"
        default: return "편의시설"
        }
    }

    var locality: String {
        [region == "jejuCity" ? "제주시" : "서귀포시", district, village].compactMap { $0 }.joined(separator: " ")
    }

    var indoorLabel: String {
        guard let isIndoor else { return "실내외 미확인" }
        return isIndoor ? "실내" : "야외"
    }

    var visitLabel: String {
        guard let minutes = expectedVisitMinutes else { return "체류시간 미확인" }
        return "체류 약 \(minutes)분"
    }

    var displayTags: [String] {
        let labels = ["localFood": "향토 음식", "ocean": "바다", "culture": "문화", "market": "시장",
                      "quiet": "조용한 곳", "walk": "산책", "sunset": "노을", "coffee": "커피"]
        return moodTags.map { labels[$0] ?? $0 }
    }

    var details: String {
        var lines = [locality]
        if let phoneNumber, !phoneNumber.isEmpty { lines.append(phoneNumber) }
        for interval in openingHours.intervals {
            lines.append("\(interval.weekdays.joined(separator: ", ")) \(interval.opensAt)–\(interval.closesAt)")
        }
        if let note = openingHours.note, !note.isEmpty { lines.append(note) }
        if !moodTags.isEmpty { lines.append(displayTags.joined(separator: " · ")) }
        return lines.joined(separator: "\n")
    }

    func matches(_ query: String) -> Bool {
        if query.isEmpty { return true }
        let values = [name, address, locality, categoryName, filter] + moodTags + displayTags
        return values.contains { $0.localizedCaseInsensitiveContains(query) }
    }
}
