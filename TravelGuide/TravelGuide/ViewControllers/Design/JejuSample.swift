import UIKit
import CoreLocation

struct SavedCourse: Codable, Equatable {
    let key: String
    let title: String
    let mode: String
    let transport: String
    let ids: [String]
}

extension Place {
    func distance(to other: Place) -> Double {
        CLLocation(latitude: latitude, longitude: longitude)
            .distance(from: CLLocation(latitude: other.latitude, longitude: other.longitude))
    }
}

struct JejuWeatherPreview {
    enum Sky { case rain, wind, clear, cloud, snow }
    let sky: Sky
    let label: String
    let temperature: Int
    let detail: String
    /// 추천 플랜. A는 야외, B는 실내 대체.
    let plan: String
    let headline: String
    let guide: (title: String, subtitle: String, avoid: String, rest: String)
}

enum JejuSample {
    static var selectedPlace: Place?
    // 기존 화면의 표시 형식을 유지하고 장소 원본은 ID로 다시 찾는다.
    static var selectedEntry: LegacyPlaceEntry? {
        guard let place = selectedPlace else { return nil }
        return LegacyPlaceEntry(place: PlaceCatalog.shared.byID[place.id] ?? place)
    }
    static var discoverEntries: [LegacyPlaceEntry] {
        [LegacyPlaceEntry(place: catalogPlaces.first)]
    }
    static var weatherIndex = 0
    static var categoryIndex = 0
    static var routeDraft: [String]?

    static var catalogPlaces: [Place] { PlaceCatalog.shared.places }
    static let discoverFilters = ["전체", "맛집·시장", "카페·공원", "산책·액티비티", "문화·관광", "한라산", "숙소", "편의시설"]
    static var rainEntries: [Place] { catalogPlaces.filter { $0.moodTags.contains("비 오는 날에 좋음") } }
    static var indoorEntries: [Place] { catalogPlaces.filter { $0.isIndoor == true } }

    private static var destinations: [Place] {
        catalogPlaces.filter {
            $0.filter != "편의시설" && $0.area != "central" && $0.category != "lodging"
        }
    }

    static var moodFeature: [Place] {
        let destinations = self.destinations
        return ["beach", "park", "cafe", "restaurant", "museum"].compactMap { category in
            destinations.first { $0.category == category }
        }
    }

    static func rankedPlaces(active: Bool) -> [Place] {
        let categories = active ? ["walkingTrail", "beach", "park", "touristAttraction"] : ["restaurant", "cafe", "museum", "market"]
        let destinations = self.destinations
        return categories.compactMap { category in destinations.first { $0.category == category } }
    }

    /// 같은 동네를 우선해 가까운 순으로 방문 후보를 고른다.
    static func proposal(active: Bool, hours: Int, transport: String = "자동차") -> [String] {
        guard let first = rankedPlaces(active: active).first else { return [] }
        let count = [2: 2, 4: 3, 6: 5][hours] ?? 3
        let nearby = destinations.filter { $0.id != first.id && $0.category != first.category && $0.region == first.region }
            .map { ($0, first.distance(to: $0)) }.sorted { $0.1 < $1.1 }
        var ids = [first.id]
        for (place, _) in nearby {
            if ids.count == count { break }
            let stops = schedule(ids: ids + [place.id], transport: transport, start: 0)
            if let last = stops.last, last.arrive + last.stay <= hours * 60 { ids.append(place.id) }
        }
        return ids
    }

    static let transports: [(name: String, factor: Double)] = [("자동차", 1), ("버스", 1.7), ("도보", 3.4), ("자전거", 2.2)]

    static func factor(_ transport: String) -> Double {
        transports.first { $0.name == transport }?.factor ?? 1
    }

    static func clockText(_ minutes: Int) -> String {
        String(format: "%02d:%02d", (minutes / 60) % 24, minutes % 60)
    }

    struct Stop {
        let place: Place
        let travel: Int
        let stay: Int
        let arrive: Int
    }

    /// 출발 위치가 없는 시연 경로는 첫 장소에서 시작한다. 직선거리 기준의 예시 시간이다.
    static func schedule(ids: [String], transport: String, start: Int) -> [Stop] {
        var clock = start
        var previous: Place?
        return PlaceCatalog.shared.resolve(ids).map { place in
            let meters = previous?.distance(to: place) ?? 0
            let travel = Int(ceil(meters / 500 * factor(transport)))
            let stay = Int(place.expectedVisitMinutes ?? 55)
            let stop = Stop(place: place, travel: travel, stay: stay, arrive: clock + travel)
            previous = place
            clock = stop.arrive + stay
            return stop
        }
    }

    static func totalMinutes(ids: [String], transport: String) -> Int {
        schedule(ids: ids, transport: transport, start: 0).reduce(0) { $0 + $1.travel }
    }

    static let weatherPreviews: [JejuWeatherPreview] = [
        JejuWeatherPreview(sky: .rain, label: "비", temperature: 14, detail: "비와 강풍", plan: "B", headline: "지금 여기는 비",
                           guide: ("비가 반가운 제주", "폭포와 숲길에서 만나는 비 오는 날의 풍경", "도착할 때 비가 적은 권역", "가까운 실내, 영업 중인 곳")),
        JejuWeatherPreview(sky: .wind, label: "강풍", temperature: 15, detail: "돌풍", plan: "B", headline: "지금 여기는 강풍",
                           guide: ("바람을 피해 걷는 제주", "바람이 덜한 숲길과 돌담 사이 풍경", "도착할 때 바람이 약한 권역", "가까운 실내, 영업 중인 곳")),
        JejuWeatherPreview(sky: .clear, label: "맑음", temperature: 18, detail: "맑음", plan: "A", headline: "지금 여기는 맑음",
                           guide: ("맑아서 좋은 제주", "바다와 숲길이 또렷하게 보이는 풍경", "도착할 때 사람이 덜 붐비는 권역", "가까운 카페, 영업 중인 곳")),
        JejuWeatherPreview(sky: .cloud, label: "흐림", temperature: 16, detail: "흐림", plan: "A", headline: "지금 여기는 흐림",
                           guide: ("흐려도 좋은 제주", "잔잔한 바다와 숲길에서 만나는 풍경", "도착할 때 날씨가 안정적인 권역", "가까운 카페, 영업 중인 곳")),
        JejuWeatherPreview(sky: .snow, label: "눈", temperature: 1, detail: "눈", plan: "B", headline: "지금 여기는 눈",
                           guide: ("눈이 내린 고요한 제주", "눈 덮인 숲길과 따뜻한 실내의 풍경", "도착할 때 눈이 적은 권역", "가까운 실내, 영업 중인 곳")),
    ]

    static let weatherCategories: [(name: String, planA: [String], planB: [String])] = {
        func picks(_ categories: [String], indoor: Bool) -> [String] {
            let candidates = destinations.filter { categories.contains($0.category) && (!indoor || $0.isIndoor == true) }
            guard let first = candidates.first else { return [] }
            let next = candidates.dropFirst().min { first.distance(to: $0) < first.distance(to: $1) }
            return [first, next].compactMap { $0?.id }
        }
        let indoors = picks(["museum", "cafe"], indoor: true)
        return [
            ("액티비티", picks(["walkingTrail", "beach"], indoor: false), indoors),
            ("웰니스", picks(["park", "walkingTrail"], indoor: false), indoors),
            ("맛집 탐방", picks(["restaurant", "market"], indoor: false), picks(["restaurant", "cafe"], indoor: true)),
        ]
    }()
}

/// 기존 샘플 모델을 참조하는 화면의 호환용 값. 목록 전체를 복제하지 않는다.
struct LegacyPlaceEntry {
    let place: Place?
    var id: String { place?.id ?? "" }
    var title: String { place?.name ?? "장소 정보 없음" }
    var image: UIImage? { place?.image }
    var badge: String { place?.categoryName ?? "미확인" }
    var isIndoor: Bool { place?.isIndoor == true }
    var stayMinutes: Int64 { place?.expectedVisitMinutes ?? 55 }
    var summary: String { place?.address ?? "" }
    var story: String { place?.details ?? "장소 목록을 확인해 주세요." }
}

enum Itinerary {
    static func contains(_ id: String) -> Bool { JourneyStore.shared.ids(.itinerary).contains(id) }
    static func toggle(_ id: String) {
        guard PlaceCatalog.shared.byID[id] != nil else { return }
        JourneyStore.shared.toggle(.itinerary, id: id)
    }
}
