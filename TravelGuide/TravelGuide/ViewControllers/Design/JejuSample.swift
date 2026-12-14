import UIKit

/// 시안(`jeju-sai-chat-onboarding.html`)의 시연용 장소·코스 데이터.
/// 실제 장소 데이터(`docs/spec/place-model.md`)가 연결되기 전까지 화면이 쓰는 샘플이다.
struct JejuPlace {
    enum Benefit {
        case event, deal
        var label: String { self == .event ? "오늘 이벤트" : "오늘 특가" }
    }

    let id: String
    let name: String
    /// 출발지점에서 차로 걸리는 시간(분).
    let minutes: Int
    let art: String
    let caption: String
    /// 시안의 방문 시간대 또는 추천 시각.
    let time: String
    /// 지도 위치(0~100, 퍼센트).
    let point: CGPoint
    let benefit: Benefit?
    let isIndoor: Bool

    var image: UIImage? { UIImage(named: art) }

    /// 체류 시간(분). 시간 범위가 있으면 그 길이, 없으면 55분.
    var stayMinutes: Int {
        let parts = time.split(whereSeparator: { "–-".contains($0) }).map(String.init)
        guard parts.count == 2, let start = JejuSample.clock(parts[0]), let end = JejuSample.clock(parts[1]), end > start else { return 55 }
        return end - start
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
    static let places: [String: JejuPlace] = {
        let list = [
            JejuPlace(id: "book", name: "동네 책방", minutes: 16, art: "ArtBook", caption: "책 한 권과 머무는 오후", time: "15:00–15:40", point: CGPoint(x: 20, y: 49), benefit: .event, isIndoor: true),
            JejuPlace(id: "cafe", name: "애월 로컬 카페", minutes: 9, art: "ArtCafe", caption: "향긋한 커피 한 잔의 여유", time: "16:30–17:30", point: CGPoint(x: 55, y: 56), benefit: .deal, isIndoor: true),
            JejuPlace(id: "sunset", name: "해안 노을 스팟", minutes: 18, art: "ArtCoast", caption: "바다 위로 번지는 노을", time: "17:28", point: CGPoint(x: 81, y: 43), benefit: .event, isIndoor: false),
            JejuPlace(id: "coast", name: "애월 해안 산책", minutes: 12, art: "ArtCoast", caption: "파도 소리 따라 걷는 해안길", time: "14:30–15:20", point: CGPoint(x: 22, y: 42), benefit: nil, isIndoor: false),
            JejuPlace(id: "forest", name: "제주 돌담 숲길", minutes: 28, art: "ArtForest", caption: "돌담 사이로 이어진 숲길", time: "13:00–14:00", point: CGPoint(x: 77, y: 70), benefit: nil, isIndoor: false),
            JejuPlace(id: "grove", name: "제주 마을 숲길", minutes: 17, art: "ArtForest", caption: "초록 바람이 머무는 마을 숲", time: "14:00–14:50", point: CGPoint(x: 42, y: 54), benefit: nil, isIndoor: false),
            JejuPlace(id: "roastery", name: "동네 로스터리 카페", minutes: 14, art: "ArtCafe", caption: "원두 향 가득한 동네 로스터리", time: "14:30–15:10", point: CGPoint(x: 64, y: 37), benefit: nil, isIndoor: true),
            JejuPlace(id: "spa", name: "제주 돌담 족욕", minutes: 16, art: "ArtForest", caption: "따뜻한 돌담 족욕 한 시간", time: "15:00–16:00", point: CGPoint(x: 41, y: 68), benefit: nil, isIndoor: true),
            JejuPlace(id: "gallery", name: "애월 실내 전시", minutes: 15, art: "ArtBook", caption: "제주 작가의 이야기를 만나요", time: "15:00–16:20", point: CGPoint(x: 23, y: 43), benefit: .event, isIndoor: true),
            JejuPlace(id: "food", name: "애월 로컬 맛집", minutes: 19, art: "ArtFood", caption: "제주의 맛을 한 상 가득", time: "18:00–19:00", point: CGPoint(x: 76, y: 69), benefit: nil, isIndoor: true),
            JejuPlace(id: "market", name: "로컬 시장", minutes: 20, art: "ArtFood", caption: "활기 넘치는 시장 골목", time: "12:30–13:30", point: CGPoint(x: 42, y: 75), benefit: nil, isIndoor: false),
        ]
        return Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
    }()

    static func place(_ id: String) -> JejuPlace { places[id]! }

    /// 운영시간 경고를 확인할 수 있도록 정한 시연 값이다.
    static let openingHours: [String: Place.OpeningHours] = {
        let daily = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]
        return [
            "cafe": .init(status: "weekly", intervals: [
                .init(weekdays: daily, opensAt: "09:00", closesAt: "18:30"),
            ], note: nil),
            "roastery": .init(status: "weekly", intervals: [
                .init(weekdays: daily, opensAt: "10:00", closesAt: "17:00"),
            ], note: nil),
            "coast": .init(status: "alwaysOpen", intervals: [], note: nil),
        ]
    }()

    // MARK: 이동 시간

    static let transports: [(name: String, factor: Double)] = [("자동차", 1), ("버스", 1.7), ("도보", 3.4), ("자전거", 2.2)]

    static func factor(_ transport: String) -> Double {
        transports.first { $0.name == transport }?.factor ?? 1
    }

    static func clock(_ text: String) -> Int? {
        let parts = text.split(separator: ":").compactMap { Int($0) }
        return parts.count == 2 ? parts[0] * 60 + parts[1] : nil
    }

    static func clockText(_ minutes: Int) -> String {
        String(format: "%02d:%02d", (minutes / 60) % 24, minutes % 60)
    }

    /// 두 장소 사이 이동 시간(자동차 기준, 분).
    static func legMinutes(from a: JejuPlace, to b: JejuPlace) -> Int {
        max(5, Int((hypot(b.point.x - a.point.x, b.point.y - a.point.y) / 3).rounded()))
    }

    static func totalMinutes(ids: [String], transport: String) -> Int {
        schedule(ids: ids, transport: transport, start: 0).travelMinutes
    }

    struct Stop {
        let place: JejuPlace
        let travel: Int
        let stay: Int
        let arrive: Int
    }

    struct Schedule {
        let stops: [Stop]

        var travelMinutes: Int {
            stops.reduce(0) { total, stop in total + stop.travel }
        }
    }

    static func schedule(ids: [String], transport: String, start: Int) -> Schedule {
        var clock = start
        let factor = factor(transport)
        let stops = ids.enumerated().map { index, id in
            let current = place(id)
            let base = index == 0 ? current.minutes : legMinutes(from: place(ids[index - 1]), to: current)
            let travel = Int((Double(base) * factor).rounded())
            let stop = Stop(place: current, travel: travel, stay: current.stayMinutes, arrive: clock + travel)
            clock = stop.arrive + stop.stay
            return stop
        }
        return Schedule(stops: stops)
    }

    // MARK: 로컬 무드 추천

    /// 온보딩 응답이 연결되기 전까지 쓰는 기본 취향(맛집, 힐링).
    static let defaultThemeStops: [String] = ["food", "cafe", "roastery", "market", "grove", "forest", "spa"]

    static func rankedPlaces(active: Bool) -> [String] {
        let order = active
            ? ["coast", "grove", "sunset", "forest", "market", "cafe", "food", "book", "roastery", "gallery", "spa"]
            : ["cafe", "roastery", "book", "spa", "grove", "food", "gallery", "coast", "sunset", "market", "forest"]
        func score(_ id: String) -> Int { (defaultThemeStops.contains(id) ? 7 : 0) - order.firstIndex(of: id)! }
        return order.sorted { score($0) > score($1) }
    }

    /// 남은 시간(2/4/6시간)과 컨디션에 맞춘 오늘의 맞춤 코스.
    static func proposal(active: Bool, hours: Int, transport: String = "자동차") -> [String] {
        let count = [2: 2, 4: 3, 6: 5][hours] ?? 3
        var ids: [String] = []
        for id in rankedPlaces(active: active) {
            if ids.count == count { break }
            let next = ids + [id]
            if totalMinutes(ids: next, transport: transport) + next.count * 25 <= hours * 60 { ids.append(id) }
        }
        return ids.isEmpty ? [rankedPlaces(active: active)[0]] : ids
    }

    /// 로컬 무드 화면 상단 사진에 순서대로 보여 줄 장소.
    static let moodFeature = ["coast", "sunset", "cafe", "grove"]

    // MARK: 날씨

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

    static let weatherCategories: [(name: String, planA: [String], planB: [String])] = [
        ("액티비티", ["coast", "sunset", "forest", "market"], ["gallery", "cafe", "book", "food"]),
        ("웰니스", ["grove", "forest", "spa", "cafe"], ["spa", "cafe", "book", "gallery"]),
        ("맛집 탐방", ["food", "market", "cafe", "roastery"], ["food", "cafe", "roastery", "market"]),
    ]
}

// MARK: - 화면 사이에서 공유하는 선택값

extension JejuSample {
    /// 날씨 지도에서 고른 시연 날씨와 카테고리. 날씨 코스 화면이 이어서 쓴다.
    static var weatherIndex = 0
    static var categoryIndex = 0
}

/// 저장한 한라산 코스의 선택값. 코스, 출발 시각, 산행 전·하산 후에 추가한 장소를 담는다.
struct HallaSaved: Codable, Equatable {
    let courseID: String
    let startHour: Int
    let before: [String]
    let after: [String]
}

/// 저장한 코스. 앱을 다시 열어도 남도록 `UserDefaults`에 JSON으로 둔다.
struct SavedCourse: Codable, Equatable {
    let key: String
    let title: String
    let mode: String
    let transport: String
    let ids: [String]
    /// 한라산 코스일 때만 있다. 이전에 저장한 코스에는 없으므로 옵셔널이다.
    var halla: HallaSaved? = nil
    /// 저장 화면에서 쓰는 값. 이전에 저장한 코스에는 없으므로 모두 옵셔널이다.
    var id: String? = nil
    var savedAt: Date? = nil
    /// 사용자가 바꾼 이름. 없으면 `title`을 쓴다.
    var customName: String? = nil

    var displayName: String { customName ?? title }
}

extension SavedCourse {
    /// 저장 목록과 마이 화면에 보여 주는 경로 요약.
    var routeSummary: String {
        guard let halla, let course = DemoHallaData().courses.first(where: { $0.id == halla.courseID }) else {
            return ids.map { JejuSample.place($0).name }.joined(separator: " → ")
        }
        func names(_ ids: [String]) -> String { ids.compactMap { HallaExtras.resolve($0)?.title }.joined(separator: " → ") }
        var lines: [String] = []
        if !halla.before.isEmpty { lines.append("산행 전 · \(names(halla.before))") }
        lines.append("\(course.trailhead) → \(course.gateName) → \(course.downName)")
        if !halla.after.isEmpty { lines.append("하산 후 · \(names(halla.after))") }
        return lines.joined(separator: "\n")
    }

    /// 요약 아래 한 줄. 한라산은 출발 시각과 거리, 그 밖의 코스는 이동수단과 이동 시간.
    var factsLine: String {
        guard let halla, let course = DemoHallaData().courses.first(where: { $0.id == halla.courseID }) else {
            return "\(transport) · 이동 약 \(JejuSample.totalMinutes(ids: ids, transport: transport))분 · \(ids.count)곳"
        }
        return "한라산 · \(String(format: "%02d", halla.startHour)):00 출발 · 편도 \(course.km)km · 왕복 약 \(HallaPlanner.duration(course.totalMinutes))"
    }
}

enum SavedCourses {
    private static let storageKey = "jejusai-saved-courses"

    static var all: [SavedCourse] {
        get {
            guard let data = UserDefaults.standard.data(forKey: storageKey),
                  let list = try? JSONDecoder().decode([SavedCourse].self, from: data) else { return [] }
            return list
        }
        set {
            UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: storageKey)
        }
    }

    static func contains(_ key: String) -> Bool { all.contains { $0.key == key } }

    /// 저장 화면에서 [열기]·[이 코스로 출발]을 누르면 여기에 담는다. 코스 화면이 이 값을 읽어 저장한 내용 그대로 연다.
    static var pendingOpen: SavedCourse?

    /// 저장 목록에 넣거나 뺀다. 저장된 상태가 되면 `true`.
    @discardableResult
    static func toggle(_ course: SavedCourse) -> Bool {
        var list = all
        if let index = list.firstIndex(where: { $0.key == course.key }) {
            list.remove(at: index)
            all = list
            return false
        }
        var added = course
        if added.id == nil { added.id = UUID().uuidString }
        if added.savedAt == nil { added.savedAt = Date() }
        list.append(added)
        all = list
        return true
    }
}

// MARK: - 장소 목록(발견, 비 오는 날)

/// 목록 카드와 상세 화면이 함께 쓰는 장소 정보.
struct PlaceEntry {
    let id: String
    let title: String
    let summary: String
    let story: String
    let art: String
    /// 사진 위에 올리는 분류 표시. 예: "🥾 트레킹 · 액티비티".
    let badge: String
    /// 목록 위 필터에 쓰는 분류 이름.
    let filter: String
    let isIndoor: Bool
    let stayMinutes: Int
    /// 카드 아래 태그. 예: "로컬 큐레이션".
    let extraTag: String

    var image: UIImage? { UIImage(named: art) }

    /// ID로 발견, 비 오는 날 목록에서 장소를 찾는다.
    static func find(_ id: String) -> PlaceEntry? {
        (JejuSample.discoverEntries + JejuSample.rainEntries.enjoy + JejuSample.rainEntries.rest).first { $0.id == id }
    }
}

extension JejuSample {
    static let discoverFilters = ["전체", "로컬 맛집", "힐링 · 웰니스", "트레킹 · 액티비티", "문화 · 공간"]

    static let discoverEntries: [PlaceEntry] = {
        func entry(_ id: String, _ title: String, _ filter: String, _ icon: String, _ art: String, indoor: Bool, stay: Int, _ summary: String, _ story: String) -> PlaceEntry {
            PlaceEntry(id: id, title: title, summary: summary, story: story, art: art, badge: "\(icon) \(filter)",
                       filter: filter, isIndoor: indoor, stayMinutes: stay, extraTag: "로컬 큐레이션")
        }
        return [
            entry("coast", "애월 해안 산책", "트레킹 · 액티비티", "🥾", "DiscAewol", indoor: false, stay: 40,
                  "검은 현무암과 바닷바람을 가까이 느끼는 느린 산책길.", "날씨가 맑다면 바다를 바라보며 걷기 좋아요. 거센 바람과 비가 올 때는 실내 대안을 추천합니다."),
            entry("cafe", "바다가 보이는 동네 카페", "힐링 · 웰니스", "🌿", "DiscCafe", indoor: true, stay: 50,
                  "바다를 바라보며 잠깐 쉬어가는 작은 카페 콘셉트.", "창가에서 풍경을 바라보며 머무는 경험을 추천해요. 실제 영업시간은 확인이 필요합니다."),
            entry("food", "제주 향토 한 상", "로컬 맛집", "🍊", "DiscFood", indoor: true, stay: 55,
                  "제주 식재료와 지역 음식을 천천히 맛보는 한 끼.", "획일적인 인기 순위 대신 지역의 식문화에 집중해 큐레이션하는 장소 유형입니다."),
            entry("bookshop", "돌담 사이 독립책방", "문화 · 공간", "🎨", "DiscBookshop", indoor: true, stay: 35,
                  "제주를 담은 작은 책들과 동네의 이야기를 만나는 곳.", "로컬 책방과 작은 문화공간은 제주만의 분위기를 발견하는 데 어울려요."),
            entry("forest", "조용한 숲속 웰니스", "힐링 · 웰니스", "🌿", "DiscWellness", indoor: false, stay: 55,
                  "나무와 돌담 사이에서 천천히 쉬어가는 힐링 경험.", "비나 강풍이 있을 때는 실내 대체 장소로 변경할 수 있도록 설계했습니다."),
            entry("sunset", "바다 노을 전망 포인트", "트레킹 · 액티비티", "🥾", "DiscAewol", indoor: false, stay: 35,
                  "해 질 무렵 특히 인상적인 바다 풍경을 감상하는 곳.", "예상 일몰 시간과 남은 여행 시간을 연동하면 유용한 장소 유형이에요."),
            entry("market", "동네 시장 간식 탐방", "로컬 맛집", "🍊", "DiscFood", indoor: true, stay: 40,
                  "작은 먹거리를 찾아 골목을 천천히 돌아보는 코스.", "시장 전체를 하나의 문화와 맛의 경험으로 소개하는 방식이에요."),
            entry("gallery", "제주 로컬 아트 공간", "문화 · 공간", "🎨", "DiscBookshop", indoor: true, stay: 45,
                  "지역의 작가와 문화를 만날 수 있는 작은 실내 공간.", "비가 오는 날 추천 우선순위를 높이는 실내 문화 장소 유형입니다."),
            entry("brunch", "따뜻한 로컬 브런치", "로컬 맛집", "🍊", "DiscCafe", indoor: true, stay: 55,
                  "천천히 식사를 하며 여행의 리듬을 고르는 장소.", "컨디션이 낮을 때 이동 거리를 줄인 음식·휴식 중심 코스에 어울려요."),
            entry("oreum", "오름 전망 산책", "트레킹 · 액티비티", "🥾", "DiscAewol", indoor: false, stay: 65,
                  "작은 언덕을 걸으며 제주 자연을 넓게 바라보는 시간.", "활동적인 여행을 좋아하고 날씨가 좋은 경우 추천하는 유형입니다."),
        ]
    }()

    static let rainFilters = ["전체", "야외 명소", "실내 쉼터"]

    /// 비 오는 날 즐길 곳(enjoy)과 쉬어 갈 곳(rest).
    static let rainEntries: (enjoy: [PlaceEntry], rest: [PlaceEntry]) = {
        func entry(_ id: String, _ title: String, _ art: String, indoor: Bool, stay: Int, area: String, _ summary: String, _ note: String) -> PlaceEntry {
            PlaceEntry(id: id, title: title, summary: summary, story: note, art: art,
                       badge: indoor ? "☕ 실내 쉼터" : "🌧 야외 명소", filter: indoor ? "실내 쉼터" : "야외 명소",
                       isIndoor: indoor, stayMinutes: stay, extraTag: area)
        }
        let enjoy = [
            entry("eongttol", "엉또폭포", "ArtFalls", indoor: false, stay: 35, area: "서귀포 · 약 26.8km",
                  "산지에 큰비가 온 뒤, 평소 마른 절벽에서 물줄기를 볼 수도 있어요.", "미끄럼 방지 신발을 신고, 아이 손을 꼭 잡아 주세요."),
            entry("saryeoni", "사려니숲길", "ArtForest", indoor: false, stay: 120, area: "제주시 · 약 35km",
                  "가벼운 비가 내리면 삼나무 숲의 향과 소리가 더 선명해져요.", "우비, 방수 신발, 생수를 챙기세요."),
            entry("bijarim", "비자림", "ArtForest", indoor: false, stay: 55, area: "제주시 구좌읍",
                  "빗방울이 남은 비자나무 사이로 천천히 산책하기 좋아요.", "우비를 챙기세요. 일부 경사는 유모차 동행에 도움이 필요해요."),
            entry("jeolmul", "절물자연휴양림", "ArtForest", indoor: false, stay: 60, area: "제주시 봉개동",
                  "삼나무 사이 데크길에서 잔잔한 빗소리를 들을 수 있어요.", "젖은 나무데크는 미끄러우니 조심하세요."),
        ]
        let rest = [
            entry("kimtschang", "제주도립 김창열미술관", "ArtGallery", indoor: true, stay: 60, area: "제주시 한림읍",
                  "빗소리를 뒤로하고 물방울을 그린 회화에 집중할 수 있어요.", "반려동물 출입이 제한돼요."),
            entry("museum", "국립제주박물관", "ArtBook", indoor: true, stay: 65, area: "제주시 일주동로",
                  "비를 피하면서 제주와 탐라의 이야기를 둘러볼 수 있어요.", "어린이박물관을 함께 이용할 수 있어요."),
            entry("bunker", "빛의 벙커", "ArtGallery", indoor: true, stay: 65, area: "서귀포 성산읍",
                  "제주 옛 통신 벙커 안에서 빛과 음악을 감상할 수 있어요.", "어두운 공간과 큰 소리에 민감하다면 참고하세요."),
            entry("gidang", "기당미술관", "ArtBook", indoor: true, stay: 45, area: "서귀포시",
                  "촘촘한 빗속에서 변시지 화백의 제주 풍경을 감상하기 좋아요.", "7세 이하는 보호자와 함께 입장해요."),
        ]
        return (enjoy, rest)
    }()
}

/// 좋아요한 장소 ID 목록.
enum FavoritePlaces {
    private static let storageKey = "jejusai-favorite-places"

    static var ids: [String] {
        get { UserDefaults.standard.stringArray(forKey: storageKey) ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: storageKey) }
    }

    static func contains(_ id: String) -> Bool { ids.contains(id) }

    @discardableResult
    static func toggle(_ id: String) -> Bool {
        var list = ids
        if let index = list.firstIndex(of: id) {
            list.remove(at: index)
            ids = list
            return false
        }
        list.append(id)
        ids = list
        return true
    }

    /// 저장한 ID에 해당하는 장소(발견, 비 오는 날 목록 모두에서 찾는다).
    static var entries: [PlaceEntry] {
        let all = JejuSample.discoverEntries + JejuSample.rainEntries.enjoy + JejuSample.rainEntries.rest
        return ids.compactMap { id in all.first { $0.id == id } }
    }
}

extension JejuSample {
    /// 목록에서 상세 화면으로 넘길 장소.
    static var selectedEntry: PlaceEntry?
}

/// 코스에 담은 장소(담은 일정).
enum Itinerary {
    private static let storageKey = "jejusai-itinerary"

    static var ids: [String] {
        get { UserDefaults.standard.stringArray(forKey: storageKey) ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: storageKey) }
    }

    static func contains(_ id: String) -> Bool { ids.contains(id) }

    @discardableResult
    static func toggle(_ id: String) -> Bool {
        var list = ids
        if let index = list.firstIndex(of: id) {
            list.remove(at: index)
            ids = list
            return false
        }
        list.append(id)
        ids = list
        return true
    }
}
