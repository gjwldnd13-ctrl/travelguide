import Foundation
import CoreLocation

enum HallaSeason {
    case winter, summer

    var name: String { self == .winter ? "동절기" : "하절기" }

    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .gmt
        return calendar
    }()
}

enum HallaGoal: String, CaseIterable {
    case summit, ridge, short

    var title: String {
        switch self {
        case .summit: "정상(백록담) 도전"
        case .ridge: "윗세오름 능선"
        case .short: "가벼운 산책"
        }
    }
}

struct HallaCourse {
    static let ids = ["seongpanak", "gwaneumsa", "eorimok", "yeongsil", "donnaeko", "eoseungsaengak", "seokguram"]

    let id: String
    let place: Place
    let access: Place.TrailAccess
    let bundledPlace: Place?

    var name: String { place.name }
    var requiresReservation: Bool { place.reservationPolicy != nil }
    var goal: HallaGoal {
        switch id {
        case "seongpanak", "gwaneumsa": .summit
        case "eoseungsaengak", "seokguram": .short
        default: .ridge
        }
    }
    var type: String {
        switch goal {
        case .summit: "정상 코스"
        case .ridge: "일반 코스"
        case .short: "짧은 코스"
        }
    }
    var trailhead: String {
        access.from ?? bundledPlace?.trailAccess?.from ?? place.reservationPolicy?.sections.first?.from ?? "\(name) 입구"
    }
    var checkpointName: String? { place.summitCheckpoint?.name }
    var officialDestination: String? { access.to ?? bundledPlace?.trailAccess?.to }
    var descent: Place.TrailAccess.Checkpoint? {
        guard let destination = officialDestination else { return access.descentPoints.first }
        return access.descentPoints.first { $0.name == destination }
    }
    var destination: String? { officialDestination ?? descent?.name }
    var climbMinutes: Int? {
        place.summitRoute?.oneWayMinutes ?? place.usageTime?.oneWayMinutes ?? place.usageTime?.ascentMinutes
            ?? bundledPlace?.usageTime?.oneWayMinutes
    }
    var difficultySections: [Place.TrailAccess.TrailSection] { access.sections ?? bundledPlace?.trailAccess?.sections ?? [] }
    var roundTripMinutes: Int? { place.summitRoute?.roundTripMinutes }
    // SC-12의 코스 소개와 4단계 표시. 공식 구간 등급과 구분한다.
    var previewInfo: (summary: String, level: Int?) {
        switch id {
        case "seongpanak": ("진달래밭대피소를 지나 백록담까지 올라요. 경사가 완만한 대신 거리가 긴 정상 코스예요.", 3)
        case "gwaneumsa": ("탐라계곡과 삼각봉을 지나며 다채로운 풍경을 만나요. 경사가 가파른 정상 코스예요.", 4)
        case "eorimok": ("사제비동산을 지나 윗세오름으로 이어지는 능선 코스예요.", 2)
        case "yeongsil": ("병풍바위와 오백나한을 바라보며 윗세오름으로 올라요.", 2)
        case "donnaeko": ("숲과 계곡을 지나 남벽분기점으로 향하는 조용한 코스예요.", 3)
        case "eoseungsaengak": ("짧은 산책 코스예요. 정상에서 한라산과 제주 북쪽 바다가 보여요.", 1)
        case "seokguram": ("석굴암 암자까지 걸어가는 짧은 코스예요. 정상까지 오르기보다 가볍게 산책하고 싶을 때 추천해요.", nil)
        default: (routeLabels.joined(separator: " → "), nil)
        }
    }
    var feature: (title: String, photo: String, fallback: String) {
        switch id {
        case "seongpanak": ("진달래밭 지나 백록담으로", "hallasan-spring", "HallaSpring")
        case "gwaneumsa": ("탐라계곡 너머 삼각봉", "hallasan-autumn", "HallaAutumn")
        case "eorimok": ("윗세오름으로 이어지는 능선", "hallasan-winter", "HallaWinter")
        case "yeongsil": ("병풍바위 따라 오르는 길", "hallasan-1", "HallaSpring")
        case "donnaeko": ("숲과 계곡을 따라 남벽으로", "hallasan-summer", "HallaSummer")
        case "eoseungsaengak": ("제주 북쪽 바다가 보이는 길", "hallasan-2", "HallaAutumn")
        default: ("구름 위로 오르는 한라산", "hallasan-3", "HallaSpring")
        }
    }

    var art: String { requiresReservation ? "ArtForest" : "ArtTerrain" }
    var mapCredit: String { ["한라산 · 카탈로그 등록 위치", place.coordinateCredit].compactMap { $0 }.joined(separator: "\n") }

    var routeLabels: [String] { [trailhead, checkpointName, destination].compactMap { $0 } }

    var durationFacts: [String] {
        let meters = place.summitRoute?.oneWayDistanceMeters ?? access.oneWayDistanceMeters ?? bundledPlace?.trailAccess?.oneWayDistanceMeters
        let distance = meters.map { "편도 \((Double($0) / 1_000).formatted())km" }
        let duration = roundTripMinutes.map { "왕복 약 \(HallaPlanner.duration($0))" }
            ?? climbMinutes.map { "편도 약 \(HallaPlanner.duration($0))" }
        let usageTime = place.usageTime
        let bounds = [usageTime?.minimumMinutes, usageTime?.maximumMinutes].compactMap { $0 }
        let range = Set(bounds).sorted().map { HallaPlanner.duration($0) }.joined(separator: "–")
        let direction = usageTime?.direction == "loop" ? "순환" : "편도"
        let publishedRange = range.isEmpty ? nil : "\(direction) \(range)"
        return [distance, duration ?? publishedRange].compactMap { $0 }
    }

    var durationSummary: String {
        durationFacts.isEmpty ? "편도 3km · 약 1시간 (예시)" : durationFacts.joined(separator: " · ")
    }

    func season(on date: Date) -> HallaSeason {
        var calendar = HallaSeason.calendar
        calendar.timeZone = TimeZone(identifier: access.timeZone) ?? calendar.timeZone
        return access.summerMonths.contains(calendar.component(.month, from: date)) ? .summer : .winter
    }

    func cutoff(in season: HallaSeason) -> String {
        season == .winter ? access.winterCutoff : access.summerCutoff
    }

    func descentTime(_ point: Place.TrailAccess.Checkpoint, in season: HallaSeason) -> String {
        season == .winter ? point.winterTime : point.summerTime
    }
}

struct HallaFacility {
    enum Kind: CaseIterable {
        case stay, food, store

        var title: String {
            switch self {
            case .stay: "숙박"
            case .food: "식당"
            case .store: "편의점"
            }
        }

        var category: String {
            switch self {
            case .stay: "lodging"
            case .food: "restaurant"
            case .store: "convenienceStore"
            }
        }
    }

    let place: Place
    let kind: Kind
    let distance: Double

    var type: String { kind.title }
    var distanceLabel: String {
        "직선거리 \(distance.formatted(.number.precision(.fractionLength(1))))km"
    }
}

struct HallaStage {
    let name: String
    let note: String
    let art: String
    var difficulty: String?
}

struct HallaEntry {
    let gate: String
    let gateName: String
    let left: Int?
    let early: Bool
    let afterCutoff: Bool
    let lateDescent: Bool
    let descentEstimate: String?

    var ok: Bool { !early && !afterCutoff && !lateDescent }
}

protocol HallaDataSource {
    var courses: [HallaCourse] { get }
    func course(_ id: String) -> HallaCourse?
    func parking(for course: HallaCourse) -> [Place]
    func facilities(_ kind: HallaFacility.Kind, near course: HallaCourse) -> [HallaFacility]
}

struct CatalogHallaData: HallaDataSource {
    var courses: [HallaCourse] { HallaCourse.ids.compactMap(course) }

    func course(_ id: String) -> HallaCourse? {
        let key = "jeju-hallasan-\(id)"
        let bundled = PlaceCatalog.bundled.byID[key]
        if let place = PlaceCatalog.shared.byID[key], let access = place.trailAccess {
            return HallaCourse(id: id, place: place, access: access, bundledPlace: bundled)
        }
        guard let bundled, let access = bundled.trailAccess else { return nil }
        return HallaCourse(id: id, place: bundled, access: access, bundledPlace: nil)
    }

    func parking(for course: HallaCourse) -> [Place] {
        var lots = [String: Place]()
        for catalog in [PlaceCatalog.bundled, PlaceCatalog.shared] {
            for place in catalog.places where place.category == "parking" &&
                (place.trailPlaceId == course.place.id || place.id == course.access.parkingPlaceId) {
                lots[place.id] = place
            }
        }
        return lots.values.sorted {
            ($0.id == course.access.parkingPlaceId ? 0 : 1, $0.name, $0.id) <
                ($1.id == course.access.parkingPlaceId ? 0 : 1, $1.name, $1.id)
        }
    }

    func facilities(_ kind: HallaFacility.Kind, near course: HallaCourse) -> [HallaFacility] {
        let start = CLLocation(latitude: course.place.latitude, longitude: course.place.longitude)
        let facilities = PlaceCatalog.shared.places.lazy.filter {
            $0.category == kind.category || $0.additionalCategories?.contains(kind.category) == true
        }.map { place in
            let location = CLLocation(latitude: place.latitude, longitude: place.longitude)
            return HallaFacility(place: place, kind: kind, distance: start.distance(from: location) / 1_000)
        }
        return Array(facilities.sorted { ($0.distance, $0.place.id) < ($1.distance, $1.place.id) }.prefix(5))
    }
}

struct HallaPlanner {
    let data: HallaDataSource
    var goal: HallaGoal
    var startHour: Int
    var startMinute = 0
    var isActivePace = false
    var date = Date()

    static let startHours = [5, 7, 9, 11]

    func course(_ id: String) -> HallaCourse? { data.course(id) }

    func entry(for course: HallaCourse) -> HallaEntry {
        let season = course.season(on: date)
        let gate = course.cutoff(in: season)
        let start = startHour * 60 + startMinute
        let gateLimit = Self.minutes(gate)
        let gateArrival = course.checkpointName == nil ? start : course.place.usageTime?.minutesToCheckpoint.map { start + $0 }
        let left = gateArrival.map { gateLimit - $0 }
        let arrival = course.climbMinutes.map { start + $0 }
        let descentLimit = course.descent.map { Self.minutes(course.descentTime($0, in: season)) }
        let lateDescent = arrival.flatMap { time in descentLimit.map { time > $0 } } ?? false
        return HallaEntry(gate: gate, gateName: course.checkpointName ?? "입산", left: left,
                          early: start < Self.minutes(course.access.opensAt),
                          afterCutoff: (left ?? (gateLimit - start)) < 0,
                          lateDescent: lateDescent, descentEstimate: arrival.map { Self.clock($0) })
    }

    func stages(for course: HallaCourse) -> [HallaStage] {
        let start = startHour * 60 + startMinute
        let season = course.season(on: date)
        let gate = course.cutoff(in: season)
        let startNote = course.checkpointName == nil ? "출발 \(Self.clock(start)) · 입산 마감 \(gate)" : "출발 \(Self.clock(start))"
        var stages = [HallaStage(name: course.trailhead, note: startNote, art: course.art)]
        if let checkpoint = course.checkpointName {
            let estimate = course.place.usageTime?.minutesToCheckpoint.map { "도착 예상 \(Self.clock(start + $0)) · " } ?? ""
            stages.append(HallaStage(name: checkpoint, note: "\(estimate)통과 마감 \(gate)", art: "ArtForest"))
        }
        if let destination = course.destination {
            var details = [course.climbMinutes.map { "도착 예상 \(Self.clock(start + $0))" }].compactMap { $0 }
            if let descent = course.descent {
                details.append("하산 시작 마감 \(course.descentTime(descent, in: season))")
            }
            stages.append(HallaStage(name: destination, note: details.joined(separator: " · "), art: "ArtTerrain"))
        }
        // 도착 지점에 직전 구간의 등급을 붙이고, 기존 통제소와 정상 시각은 유지한다.
        let grades = ["A": "어려움", "B": "보통", "C": "쉬움"]
        var position = 1
        for section in course.difficultySections {
            guard let grade = grades[section.difficulty] else { continue }
            if let index = stages[position...].firstIndex(where: { $0.name == section.to }) {
                position = index
            } else {
                stages.insert(HallaStage(name: section.to, note: "", art: "ArtForest"), at: position)
            }
            stages[position].difficulty = "\(section.from) 출발 · \(section.difficulty) \(grade)"
            position += 1
        }
        let arrival: String
        if let minutes = course.roundTripMinutes {
            arrival = "복귀 예상 \(Self.clock(start + minutes))"
        } else if let climb = course.climbMinutes {
            arrival = "복귀 예시 \(Self.clock(start + 2 * climb)) · 편도 시간의 2배 기준"
        } else {
            arrival = "왕복 약 2시간 (예시)"
        }
        stages.append(HallaStage(name: "\(course.trailhead) 복귀", note: arrival, art: course.art))
        return stages
    }

    private var preferredCourses: [HallaCourse] {
        let order: [String]
        switch goal {
        case .summit: order = ["seongpanak", "gwaneumsa", "yeongsil", "eorimok"]
        case .short: order = ["eoseungsaengak", "seokguram"]
        case .ridge: order = isActivePace ? ["eorimok", "yeongsil", "donnaeko"] : ["yeongsil", "eorimok", "donnaeko"]
        }
        return order.compactMap(course)
    }

    func recommended() -> HallaCourse? {
        let candidates = preferredCourses
        return candidates.first { entry(for: $0).ok } ?? candidates.first ?? data.courses.first
    }

    func alternatives(excluding currentID: String) -> (courses: [HallaCourse], recommendedID: String?) {
        var others = data.courses.filter { $0.id != currentID }
        let preferred = preferredCourses.first { $0.id != currentID && entry(for: $0).ok }
        guard let best = preferred ?? others.first(where: { entry(for: $0).ok }) else {
            return (others, nil)
        }
        others.removeAll { $0.id == best.id }
        others.insert(best, at: 0)
        return (others, best.id)
    }

    static func minutes(_ clock: String) -> Int {
        let parts = clock.split(separator: ":").compactMap { Int($0) }
        return parts.count == 2 ? parts[0] * 60 + parts[1] : 0
    }

    static func clock(_ total: Int) -> String {
        let day = ((total % 1440) + 1440) % 1440
        return String(format: "%02d:%02d", day / 60, day % 60)
    }

    static func duration(_ minutes: Int) -> String {
        let hour = minutes / 60, rest = minutes % 60
        return hour > 0 ? "\(hour)시간\(rest > 0 ? " \(rest)분" : "")" : "\(rest)분"
    }
}
