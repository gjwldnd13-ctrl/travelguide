import Foundation

// 한라산 화면이 쓰는 코스 데이터와 계산.
// 화면은 `HallaDataSource`만 바라본다. 지금은 시안의 시연 데이터(`DemoHallaData`)를 쓰고,
// 장소 데이터(`docs/spec/place-model.md`)가 갱신되면 구현만 바꿔 끼운다.

/// 계절은 기기의 월로 정한다. 날씨와 무관하다.
enum HallaSeason: Int, CaseIterable {
    case winter, shoulder, summer

    var name: String {
        switch self {
        case .winter: "동절기"
        case .shoulder: "춘추절기"
        case .summer: "하절기"
        }
    }

    /// 입산을 시작하는 시각.
    var opening: String {
        switch self {
        case .winter: "06:00"
        case .shoulder: "05:30"
        case .summer: "05:00"
        }
    }

    static func current(date: Date = Date(), calendar: Calendar = .current) -> HallaSeason {
        switch calendar.component(.month, from: date) {
        case 11, 12, 1, 2: .winter
        case 3, 4, 9, 10: .shoulder
        default: .summer
        }
    }
}

/// 오늘의 목표.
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

struct HallaParkingLot {
    let name: String
    let total: Int
    /// 탐방로 입구에서 떨어진 거리(km).
    let distance: Double
}

struct HallaCourse {
    let id: String
    let name: String
    let goal: HallaGoal
    var type: String {
        switch goal {
        case .summit: "정상 코스"
        case .ridge: "일반 코스"
        case .short: "짧은 코스"
        }
    }
    let requiresReservation: Bool
    /// 편도 거리(km).
    let km: Double
    /// 입구에서 정상 또는 반환점까지 오르는 시간(분).
    let upMinutes: Int
    /// 왕복 시간(분).
    let totalMinutes: Int
    /// 난이도 1~4.
    let level: Int
    let trailhead: String
    /// 계절별 입산 마감 시각(동절기, 춘추절기, 하절기 순).
    let gate: [String]
    let gateName: String
    /// 계절별 하산 시작 마감 시각.
    let down: [String]
    let downName: String
    let summary: String
    /// 하루 탐방 정원. 예약이 필요 없는 코스는 nil.
    let quota: Int?
    let lots: [HallaParkingLot]
    let art: String
    let latitude: Double
    let longitude: Double
    /// 주변 식당 이름에 붙는 지역명.
    let foodArea: String
}

/// 숙박, 식당, 편의점 한 줄.
struct HallaFacility {
    enum Kind { case stay, food, store }
    let type: String
    let name: String
    let distance: Double
    let driveMinutes: Int
    let note: String
    let kind: Kind
}

/// 코스 일정의 한 단계(출발, 입산 마감 지점, 하산 시작 지점, 복귀).
struct HallaStage {
    let name: String
    let note: String
    let art: String
}

/// 출발 시각과 계절로 계산한 입산 상태.
struct HallaEntry {
    /// 입산 마감 시각(예: "12:00").
    let gate: String
    /// 출발 시각부터 입산 마감까지 남은 분. 음수이면 마감이 지난 것이다.
    let left: Int
    let ok: Bool
    /// 입산 시작 30분 전보다 이르다.
    let early: Bool
    /// 마감까지 60분 이하로 남았다.
    let tight: Bool
    /// 정상(반환점)에 닿는 시각(분).
    let reachTop: Int
    /// 하산 시작 마감 시각(분).
    let downLimit: Int
    /// 도착이 하산 시작 마감보다 늦다.
    let late: Bool
}

protocol HallaDataSource {
    var courses: [HallaCourse] { get }
    func stays(for course: HallaCourse) -> [HallaFacility]
    func foods(for course: HallaCourse) -> [HallaFacility]
    /// 예약 가능한 남은 인원. 데이터가 없으면 nil.
    func remaining(for course: HallaCourse, dayOffset: Int, date: Date) -> Int?
    /// 주차 빈자리. 데이터가 없으면 nil.
    func parkingLeft(for course: HallaCourse, lotIndex: Int, startHour: Int, date: Date) -> Int?
    /// 시연용 예시 값이면 true. 화면에 안내 문구를 붙인다.
    var isDemo: Bool { get }
}

// MARK: - 계산

/// 목표와 출발 시각, 계절로 코스를 추천하고 입산 상태를 계산한다.
struct HallaPlanner {
    let data: HallaDataSource
    var goal: HallaGoal
    var startHour: Int
    var startMinute = 0
    var isActivePace = false
    var season: HallaSeason = .current()

    static let startHours = [5, 7, 9, 11]

    func course(_ id: String) -> HallaCourse? { data.courses.first { $0.id == id } }

    func entry(for course: HallaCourse) -> HallaEntry {
        let gate = Self.minutes(course.gate[season.rawValue])
        let start = startHour * 60 + startMinute
        let open = Self.minutes(season.opening)
        let left = gate - start
        let reachTop = start + course.upMinutes
        let downLimit = Self.minutes(course.down[season.rawValue])
        return HallaEntry(gate: course.gate[season.rawValue], left: left,
                          ok: left >= 0 && start >= open - 30, early: start < open - 30,
                          tight: left >= 0 && left <= 60, reachTop: reachTop, downLimit: downLimit,
                          late: reachTop > downLimit)
    }

    /// 코스의 4단계 일정. 시각은 출발 시각에 오르는 시간과 왕복 시간을 더해 계산한다.
    func stages(for course: HallaCourse) -> [HallaStage] {
        let start = startHour * 60 + startMinute
        let index = season.rawValue
        return [
            HallaStage(name: course.trailhead, note: "출발 \(Self.clock(start))", art: course.art),
            HallaStage(name: course.gateName, note: "입산 마감 \(course.gate[index])", art: "ArtForest"),
            HallaStage(name: course.downName,
                       note: "도착 예상 \(Self.clock(start + course.upMinutes)) · 하산 시작 마감 \(course.down[index])", art: "ArtTerrain"),
            HallaStage(name: "\(course.trailhead) 복귀", note: "복귀 예상 \(Self.clock(start + course.totalMinutes))", art: course.art),
        ]
    }

    /// 목표에 맞는 코스를 고른다. 입산할 수 있는 첫 코스를 쓴다.
    /// 지금 시각에는 어느 코스도 입산할 수 없으면(예: 입산 시작 전인 새벽) 목표에 맞는 대표 코스를 그대로 추천한다.
    /// 가장 짧은 코스로 바꾸지 않고, 입산 경고는 화면에서 따로 알려 준다.
    func recommended() -> HallaCourse {
        let fallback = data.courses.last!
        func pick(_ ids: [String]) -> HallaCourse? {
            ids.compactMap(course).first { entry(for: $0).ok }
        }
        switch goal {
        case .summit:
            return pick(["seongpanak", "gwaneumsa"]) ?? pick(["yeongsil", "eorimok"]) ?? course("seongpanak") ?? fallback
        case .short:
            return fallback
        case .ridge:
            let order = isActivePace ? ["eorimok", "yeongsil", "donnaeko"] : ["yeongsil", "eorimok", "donnaeko"]
            return pick(order) ?? course(order[0]) ?? fallback
        }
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

// MARK: - 시연 데이터

/// 시안(`jeju-sai-chat-onboarding.html`)의 한라산 시연 데이터.
struct DemoHallaData: HallaDataSource {
    let isDemo = true

    let courses: [HallaCourse] = [
        HallaCourse(id: "seongpanak", name: "성판악 코스", goal: .summit, requiresReservation: true,
                    km: 9.6, upMinutes: 270, totalMinutes: 540, level: 3, trailhead: "성판악 탐방안내소",
                    gate: ["12:00", "12:30", "13:00"], gateName: "진달래밭통제소",
                    down: ["13:30", "14:00", "14:30"], downName: "동능정상",
                    summary: "가장 완만하지만 가장 긴 정상 코스예요. 진달래밭 대피소를 지나 백록담까지 올라요.",
                    quota: 1000, lots: [HallaParkingLot(name: "성판악 탐방로 주차장", total: 120, distance: 0.1),
                                        HallaParkingLot(name: "성판악 도로변 임시주차", total: 70, distance: 0.4)],
                    art: "ArtForest", latitude: 33.3855, longitude: 126.6200, foodArea: "교래"),
        HallaCourse(id: "gwaneumsa", name: "관음사 코스", goal: .summit, requiresReservation: true,
                    km: 8.7, upMinutes: 300, totalMinutes: 570, level: 4, trailhead: "관음사 탐방안내소",
                    gate: ["12:00", "12:30", "13:00"], gateName: "삼각봉통제소",
                    down: ["13:30", "14:00", "14:30"], downName: "동능정상",
                    summary: "탐라계곡과 삼각봉을 지나는 코스로 경관이 다채롭고 경사가 가팔라요.",
                    quota: 500, lots: [HallaParkingLot(name: "관음사 탐방로 주차장", total: 90, distance: 0.1),
                                       HallaParkingLot(name: "관음사 야영장 주차장", total: 40, distance: 0.5)],
                    art: "ArtFalls", latitude: 33.4263, longitude: 126.5497, foodArea: "아라동"),
        HallaCourse(id: "eorimok", name: "어리목 코스", goal: .ridge, requiresReservation: false,
                    km: 6.8, upMinutes: 180, totalMinutes: 330, level: 2, trailhead: "어리목 탐방안내소",
                    gate: ["12:00", "14:00", "15:00"], gateName: "어리목 입구 매표소",
                    down: ["15:00", "16:00", "17:00"], downName: "윗세오름",
                    summary: "사제비동산을 지나 윗세오름까지 이어지는 능선 코스예요. 예약 없이 오를 수 있어요.",
                    quota: nil, lots: [HallaParkingLot(name: "어리목 탐방로 주차장", total: 110, distance: 0.1),
                                       HallaParkingLot(name: "어리목 입구 임시주차", total: 50, distance: 0.4)],
                    art: "ArtGallery", latitude: 33.3963, longitude: 126.4955, foodArea: "어리목"),
        HallaCourse(id: "yeongsil", name: "영실 코스", goal: .ridge, requiresReservation: false,
                    km: 5.8, upMinutes: 150, totalMinutes: 300, level: 2, trailhead: "영실 탐방안내소",
                    gate: ["12:00", "14:00", "15:00"], gateName: "영실 등반로 입구통제소",
                    down: ["15:00", "16:00", "17:00"], downName: "윗세오름",
                    summary: "병풍바위와 오백나한을 보며 오르는 코스로 윗세오름까지 편도 약 2시간 30분이에요.",
                    quota: nil, lots: [HallaParkingLot(name: "영실 탐방로 주차장", total: 100, distance: 0.1),
                                       HallaParkingLot(name: "영실 휴게소 앞 주차", total: 45, distance: 0.3)],
                    art: "ArtTerrain", latitude: 33.3515, longitude: 126.4960, foodArea: "영실"),
        HallaCourse(id: "donnaeko", name: "돈내코 코스", goal: .ridge, requiresReservation: false,
                    km: 7, upMinutes: 210, totalMinutes: 390, level: 3, trailhead: "돈내코 탐방안내소",
                    gate: ["10:00", "10:30", "11:00"], gateName: "돈내코 등반로 입구 안내소",
                    down: ["14:00", "14:30", "15:00"], downName: "남벽분기점",
                    summary: "원시림과 계곡을 지나 남벽분기점까지 가는 조용한 코스예요. 입산 마감이 가장 이르니 일찍 출발하세요.",
                    quota: nil, lots: [HallaParkingLot(name: "돈내코 탐방로 주차장", total: 60, distance: 0.1),
                                       HallaParkingLot(name: "돈내코 계곡 앞 주차", total: 30, distance: 0.5)],
                    art: "ArtFalls", latitude: 33.3125, longitude: 126.5663, foodArea: "남원"),
        HallaCourse(id: "eoseungsaengak", name: "어승생악 코스", goal: .short, requiresReservation: false,
                    km: 1.3, upMinutes: 40, totalMinutes: 80, level: 1, trailhead: "어리목 입구 매표소",
                    gate: ["16:00", "17:00", "18:00"], gateName: "어리목 입구 매표소",
                    down: ["16:00", "17:00", "18:00"], downName: "어승생악 정상",
                    summary: "가볍게 다녀오는 짧은 산책 코스예요. 정상에서 한라산과 제주 북쪽 바다가 보여요.",
                    quota: nil, lots: [HallaParkingLot(name: "어리목 탐방로 주차장", total: 110, distance: 0.2)],
                    art: "ArtCoast", latitude: 33.3935, longitude: 126.4950, foodArea: "어리목"),
    ]

    // 이름, 거리(km), 차로(분), 비고
    private typealias StayRow = (type: String, name: String, distance: Double, drive: Int)

    private let stayRows: [String: [StayRow]] = [
        "seongpanak": [("호텔", "성판악 인근 호텔 A", 3.8, 6), ("호텔", "서귀포 방면 호텔 B", 15, 22), ("모텔", "성판악 인근 모텔 A", 2.9, 5),
                       ("모텔", "교래 모텔 B", 6.1, 11), ("24시 편의점", "교래 24시 편의점", 5.4, 9)],
        "gwaneumsa": [("호텔", "제주시 방면 호텔 A", 8.5, 15), ("호텔", "관음사 인근 호텔 B", 3.2, 6), ("모텔", "아라동 모텔 A", 4.7, 9),
                      ("모텔", "관음사 인근 모텔 B", 2.4, 5), ("24시 편의점", "아라동 24시 편의점", 3.9, 7)],
        "eorimok": [("호텔", "한라산 서북 호텔 A", 4.4, 8), ("모텔", "어리목 인근 모텔 A", 3.1, 6), ("모텔", "노형 모텔 B", 9.8, 17),
                    ("24시 편의점", "어리목 24시 편의점", 2.8, 5)],
        "yeongsil": [("호텔", "영실 인근 호텔 A", 5.2, 9), ("모텔", "영실 인근 모텔 A", 3.6, 7), ("모텔", "중문 방면 모텔 B", 14, 24),
                     ("24시 편의점", "영실 24시 편의점", 3.9, 7)],
        "donnaeko": [("호텔", "서귀포 시내 호텔 A", 6.9, 13), ("모텔", "돈내코 인근 모텔 A", 3.3, 6), ("모텔", "남원 모텔 B", 8.4, 15),
                     ("24시 편의점", "서귀포 24시 편의점", 6.1, 11)],
        "eoseungsaengak": [("호텔", "한라산 서북 호텔 A", 4.4, 8), ("모텔", "어리목 인근 모텔 A", 3.1, 6), ("24시 편의점", "어리목 24시 편의점", 2.8, 5)],
    ]

    func stays(for course: HallaCourse) -> [HallaFacility] {
        (stayRows[course.id] ?? []).map { row in
            let isStore = row.type == "24시 편의점"
            return HallaFacility(type: row.type, name: row.name, distance: row.distance, driveMinutes: row.drive,
                                 note: isStore ? "24시간 영업" : "빈 객실", kind: isStore ? .store : .stay)
        }
    }

    func foods(for course: HallaCourse) -> [HallaFacility] {
        let rows: [(String, Double, String)] = [("해장국집", 4, "아침 일찍 영업"), ("흑돼지 식당", 5, "점심·저녁 영업"), ("국수 맛집", 6, "점심 영업")]
        return rows.enumerated().map { index, row in
            let distance = ((row.1 * 0.6 + Self.seed("\(course.id):food:\(index)") * 3) * 10).rounded() / 10
            let drive = Int(row.1) + Int((Self.seed("\(course.id):fd:\(index)") * 8).rounded())
            return HallaFacility(type: "식당", name: "\(course.foodArea) \(row.0)", distance: distance,
                                 driveMinutes: drive, note: row.2, kind: .food)
        }
    }

    func remaining(for course: HallaCourse, dayOffset: Int, date: Date) -> Int? {
        guard let quota = course.quota else { return nil }
        let luck = Self.seed("\(course.id):\(Self.isoDay(date, offset: dayOffset))")
        return luck < 0.08 ? 0 : Int((Double(quota) * (0.04 + luck * 0.8)).rounded())
    }

    func parkingLeft(for course: HallaCourse, lotIndex: Int, startHour: Int, date: Date) -> Int? {
        guard course.lots.indices.contains(lotIndex) else { return nil }
        let lot = course.lots[lotIndex]
        let used = Self.seed("\(course.id):\(lotIndex):\(startHour):\(Self.isoDay(date, offset: 0))") * (startHour <= 7 ? 0.95 : 0.7)
        return max(0, Int((Double(lot.total) * (1 - used)).rounded()))
    }

    /// 시안의 `hallaSeed`와 같은 방식(FNV-1a)으로 0..<1 값을 만든다. 같은 입력에는 항상 같은 값이 나온다.
    static func seed(_ text: String) -> Double {
        var hash: UInt32 = 2_166_136_261
        for unit in text.utf16 {
            hash ^= UInt32(unit)
            hash = hash &* 16_777_619
        }
        return Double(hash % 10_000) / 10_000
    }

    static func isoDay(_ date: Date, offset: Int, calendar: Calendar = .current) -> String {
        let day = calendar.date(byAdding: .day, value: offset, to: date) ?? date
        let parts = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
