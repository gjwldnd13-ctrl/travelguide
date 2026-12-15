import UIKit
import MapKit

/// 한라산 화면들이 함께 쓰는 부품.
enum HallaUI {
    enum Tone { case ok, tight, closed }

    /// 색 바탕의 안내 줄. 입산 가능 여부와 마감 임박을 알린다.
    static func banner(_ text: String, tone: Tone) -> UIView {
        // 시안 기준: 여유 있음은 초록, 마감 1시간 이내는 옅은 빨강, 입산 시작 전과 마감 후는 진한 빨강에 흰 글자.
        let colors: (text: UInt32, background: UInt32) = switch tone {
        case .ok: (0x2F5B29, 0xE3F1DE)
        case .tight: (0xC0261A, 0xFFE3DF)
        case .closed: (0xFFFFFF, 0xC0261A)
        }
        let label = JejuUI.label(text, size: 13, weight: .heavy, color: UIColor(hex: colors.text), lines: 0)
        let box = UIView()
        box.backgroundColor = UIColor(hex: colors.background)
        box.layer.cornerRadius = 12
        box.addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: box.topAnchor, constant: 10),
            label.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -10),
            label.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12),
            label.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
        ])
        box.accessibilityLabel = text
        box.isAccessibilityElement = true
        return box
    }

    /// 입산 상태 안내 줄 모음. 출발 시각이 이르거나 늦으면 경고, 아니면 남은 시간을 알린다.
    static func entryBanners(_ planner: HallaPlanner, course: HallaCourse) -> UIView {
        let entry = planner.entry(for: course)
        var lines: [(String, Tone)] = []
        if entry.early {
            lines.append(("⚠ 입산 시작 전이에요 · \(planner.season.opening)부터 입산", .closed))
        } else if !entry.ok {
            lines.append(("⚠ 이 시각엔 입산 마감 · \(entry.gate)까지 입산", .closed))
        } else if entry.tight {
            lines.append(("⏱ 입산 마감까지 \(HallaPlanner.duration(entry.left)) 남음 · \(entry.gate) 마감", .tight))
        } else {
            lines.append(("✓ 입산 마감 \(entry.gate) · \(HallaPlanner.duration(entry.left)) 남음", .ok))
        }
        if entry.ok && entry.late {
            lines.append(("⏱ \(course.downName) 도착 \(HallaPlanner.clock(entry.reachTop)) · 하산 시작 마감 \(HallaPlanner.clock(entry.downLimit))", .tight))
        }
        return JejuUI.stack(.vertical, spacing: 6, lines.map { banner($0.0, tone: $0.1) })
    }

    /// 난이도 표시(●●○○).
    static func levelText(_ level: Int) -> String {
        String(repeating: "●", count: level) + String(repeating: "○", count: max(0, 4 - level))
    }

    /// 코스의 표시용 태그(코스 종류, 편도 거리, 왕복 시간, 예약 여부).
    /// 목록 카드는 자리가 좁아서 코스 종류를 뺀다(`includesType: false`).
    static func tags(for course: HallaCourse, includesType: Bool = true) -> UIView {
        var items = [course.type, "편도 \(course.km)km", "왕복 약 \(HallaPlanner.duration(course.totalMinutes))",
                     course.requiresReservation ? "예약 필수" : "예약 불필요"]
        var colors: [(UInt32, UInt32)] = [(0x5A4E57, 0xEFE8DF), (0x1F4FB8, 0xE3ECFC), (0x5A4E57, 0xEFE8DF),
                                          course.requiresReservation ? (0x8F3C14, 0xFFEBDD) : (0x1F6B2A, 0xE4F4E4)]
        if !includesType {
            items.removeFirst()
            colors.removeFirst()
        }
        let tags = zip(items, colors).map { item, color -> PaddedLabel in
            let tag = PaddedLabel(text: item, size: 12, weight: .heavy, color: UIColor(hex: color.0), background: UIColor(hex: color.1))
            tag.allowShrink()
            return tag
        }
        let spacer = UIView()
        spacer.setContentCompressionResistancePriority(.defaultLow - 1, for: .horizontal)
        let row = JejuUI.stack(.horizontal, spacing: 6, tags + [spacer])
        row.alignment = .center
        return row
    }
}

extension HallaCourse {
    /// 지도에 그릴 시연용 경로. 탐방안내소 좌표에서 백록담 쪽으로 이어지는 선 위의 점을 쓴다. 실제 탐방로 좌표가 아니다.
    var demoStops: [(title: String, coordinate: CLLocationCoordinate2D)] {
        let peak = CLLocationCoordinate2D(latitude: 33.3617, longitude: 126.5292)
        let start = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        func point(_ t: Double) -> CLLocationCoordinate2D {
            CLLocationCoordinate2D(latitude: start.latitude + (peak.latitude - start.latitude) * t,
                                   longitude: start.longitude + (peak.longitude - start.longitude) * t)
        }
        let top = level >= 3 ? 0.95 : 0.7
        return [("1. \(trailhead)", start), ("2. \(gateName)", point(0.35)), ("3. \(downName)", point(top))]
    }
}

/// 코스 카드를 눌렀을 때 뜨는 미리보기. 지도와 설명을 보고 이 코스로 고를 수 있다.
final class HallaCoursePreviewViewController: UIViewController {
    private let course: HallaCourse
    private let planner: HallaPlanner
    private let palette: FlowPalette
    private let isChosen: Bool
    private let onChoose: () -> Void

    init(course: HallaCourse, planner: HallaPlanner, palette: FlowPalette, isChosen: Bool, onChoose: @escaping () -> Void) {
        self.course = course
        self.planner = planner
        self.palette = palette
        self.isChosen = isChosen
        self.onChoose = onChoose
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
        sheetPresentationController?.detents = [.large()]
        sheetPresentationController?.prefersGrabberVisible = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = palette.sheet

        let title = JejuUI.label(course.name, size: 24, weight: .heavy, color: palette.ink, lines: 0)
        let map = CourseMapView()
        map.showStops(course.demoStops)
        map.layer.cornerRadius = 18
        map.clipsToBounds = true
        map.heightAnchor.constraint(equalToConstant: 200).isActive = true
        let credit = JejuUI.label("한라산 · 시연 경로", size: 12, color: palette.muted)
        let summary = JejuUI.label(course.summary, size: 15, color: palette.ink, lines: 0)

        var config = UIButton.Configuration.filled()
        config.baseBackgroundColor = palette.cta
        config.baseForegroundColor = palette.ctaText
        config.cornerStyle = .large
        config.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 18, bottom: 14, trailing: 18)
        var text = AttributedString(isChosen ? "선택된 코스" : "이 코스로 선택")
        text.font = .systemFont(ofSize: 17, weight: .heavy)
        config.attributedTitle = text
        let choose = UIButton(configuration: config)
        choose.isEnabled = !isChosen
        choose.addAction(UIAction { [weak self] _ in
            self?.dismiss(animated: true) { self?.onChoose() }
        }, for: .touchUpInside)

        let stack = JejuUI.stack(.vertical, spacing: 12, [
            title, map, credit, summary, HallaUI.tags(for: course), HallaUI.entryBanners(planner, course: course), choose,
        ])
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        view.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.topAnchor, constant: 24),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -16),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -20),
        ])
    }
}

// MARK: - 코스에 넣는 장소(저장한 장소, 숙박·식당·편의점)

/// 산행 전이나 하산 후에 코스에 넣은 장소 한 곳을 화면에 보여 주기 위한 값.
struct HallaExtra {
    let title: String
    /// 분류(예: "호텔", "트레킹 · 액티비티").
    let label: String
    let image: UIImage?
}

enum HallaExtras {
    /// 숙박·식당·편의점의 키. 코스, 종류(숙박·편의점은 `s`, 식당은 `f`), 목록 순서로 정한다.
    static func facilityKey(courseID: String, isFood: Bool, index: Int) -> String {
        "fac:\(courseID):\(isFood ? "f" : "s"):\(index)"
    }

    /// 저장한 장소 ID나 숙박·식당·편의점 키로 보여 줄 값을 만든다. 찾지 못하면 nil.
    static func resolve(_ key: String, data: HallaDataSource = DemoHallaData()) -> HallaExtra? {
        if key.hasPrefix("fac:") {
            let parts = key.split(separator: ":").map(String.init)
            guard parts.count == 4, let index = Int(parts[3]),
                  let course = data.courses.first(where: { $0.id == parts[1] }) else { return nil }
            let list = parts[2] == "f" ? data.foods(for: course) : data.stays(for: course)
            guard list.indices.contains(index) else { return nil }
            return extra(for: list[index], isDemo: data.isDemo)
        }
        guard let entry = PlaceEntry.find(key) else { return nil }
        return HallaExtra(title: entry.title, label: entry.filter, image: entry.image)
    }

    static func facility(for key: String, data: HallaDataSource = DemoHallaData()) -> (course: HallaCourse, item: HallaFacility)? {
        let parts = key.split(separator: ":").map(String.init)
        guard parts.count == 4, parts[0] == "fac", let index = Int(parts[3]),
              let course = data.courses.first(where: { $0.id == parts[1] }) else { return nil }
        let list = parts[2] == "f" ? data.foods(for: course) : data.stays(for: course)
        return list.indices.contains(index) ? (course, list[index]) : nil
    }

    static func extra(for item: HallaFacility, isDemo: Bool) -> HallaExtra {
        HallaExtra(title: item.name + (isDemo ? " (예시)" : ""), label: item.type, image: tile(for: item.type))
    }

    /// 숙박·식당·편의점은 사진이 없어서 종류별 아이콘 타일로 대신한다.
    private static func spec(for type: String) -> (symbol: String, color: UInt32) {
        switch type {
        case "호텔": ("building.2.fill", 0x5B7DB1)
        case "모텔": ("bed.double.fill", 0xC98A5E)
        case "식당": ("fork.knife", 0xD9774A)
        default: ("cart.fill", 0x4E9A6B)
        }
    }

    static func tileColor(for type: String) -> UIColor { UIColor(hex: spec(for: type).color) }

    static func tile(for type: String) -> UIImage? {
        let spec = spec(for: type)
        let size = CGSize(width: 128, height: 104)
        return UIGraphicsImageRenderer(size: size).image { context in
            UIColor(hex: spec.color).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let config = UIImage.SymbolConfiguration(pointSize: 44, weight: .bold)
            guard let symbol = UIImage(systemName: spec.symbol, withConfiguration: config)?
                .withTintColor(.white, renderingMode: .alwaysOriginal) else { return }
            symbol.draw(at: CGPoint(x: (size.width - symbol.size.width) / 2, y: (size.height - symbol.size.height) / 2))
        }
    }

    static let info: [String: String] = [
        "호텔": "등산 전후로 쉬어 가기 좋은 호텔 예시예요. 체크인 시간과 조식은 방문 전에 확인하세요.",
        "모텔": "새벽 입산 전에 가볍게 묵기 좋은 모텔 예시예요. 객실 현황은 방문 전에 확인하세요.",
        "식당": "산행 전후에 식사하기 좋은 식당 예시예요. 영업시간은 방문 전에 확인하세요.",
        "24시 편의점": "산행 물품과 간식을 챙기기 좋은 24시간 편의점 예시예요.",
    ]
}

/// 숙박·식당·편의점을 눌렀을 때 뜨는 안내. 산행 전이나 하산 후 코스에 넣거나 뺀다.
final class HallaFacilityViewController: UIViewController {
    enum Position { case before, after }

    private let course: HallaCourse
    private let item: HallaFacility
    private let isDemo: Bool
    private let palette: FlowPalette
    private let current: Position?
    private let onChange: (Position?) -> Void

    /// `current`는 이미 코스에 들어 있는 위치. 없으면 nil. `onChange`는 고른 위치(빼기는 nil)를 알린다.
    init(course: HallaCourse, item: HallaFacility, isDemo: Bool, palette: FlowPalette, current: Position?,
         onChange: @escaping (Position?) -> Void) {
        self.course = course
        self.item = item
        self.isDemo = isDemo
        self.palette = palette
        self.current = current
        self.onChange = onChange
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
        sheetPresentationController?.detents = [.medium(), .large()]
        sheetPresentationController?.prefersGrabberVisible = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = palette.sheet

        let name = HallaExtras.extra(for: item, isDemo: isDemo).title
        let title = JejuUI.label(name, size: 22, weight: .heavy, color: palette.ink, lines: 0)
        let image = UIImageView(image: HallaExtras.tile(for: item.type))
        image.contentMode = .scaleAspectFit
        image.backgroundColor = HallaExtras.tileColor(for: item.type)
        image.clipsToBounds = true
        image.layer.cornerRadius = 16
        image.translatesAutoresizingMaskIntoConstraints = false
        image.heightAnchor.constraint(equalToConstant: 120).isActive = true
        image.accessibilityLabel = "\(item.type) 이미지"
        let text = JejuUI.label(HallaExtras.info[item.type] ?? "", size: 15, color: palette.ink, lines: 0)

        let tags = [item.type, "\(course.trailhead)에서 \(item.distance)km", "차로 약 \(item.driveMinutes)분", item.note].map {
            PaddedLabel(text: $0, size: 12, weight: .heavy, color: UIColor(hex: 0x5A4E57), background: UIColor(hex: 0xEFE8DF))
        }
        tags.forEach { $0.allowShrink() }
        let tagRow = JejuUI.stack(.horizontal, spacing: 6, tags + [UIView()])
        tagRow.alignment = .center

        var views: [UIView] = [title, image, text, tagRow]
        if isDemo {
            views.append(JejuUI.label("안내: 이 화면의 업소명과 정보는 실제 등록 업소가 아닌 기능 검토용 예시입니다.", size: 12, color: palette.muted, lines: 0))
        }
        if current != nil {
            views.append(actionButton("코스에서 빼기", filled: false) { [weak self] in self?.finish(nil) })
        } else {
            views.append(JejuUI.stack(.horizontal, spacing: 8, [
                actionButton("산행 전에 추가", filled: true) { [weak self] in self?.finish(.before) },
                actionButton("하산 후에 추가", filled: true) { [weak self] in self?.finish(.after) },
            ]).distributed())
        }

        let stack = JejuUI.stack(.vertical, spacing: 12, views)
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        view.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.topAnchor, constant: 24),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -16),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -20),
        ])
    }

    private func finish(_ position: Position?) {
        dismiss(animated: true) { [onChange] in onChange(position) }
    }

    private func actionButton(_ title: String, filled: Bool, action: @escaping () -> Void) -> UIButton {
        var config = filled ? UIButton.Configuration.filled() : UIButton.Configuration.tinted()
        config.baseBackgroundColor = filled ? palette.cta : palette.option
        config.baseForegroundColor = filled ? palette.ctaText : palette.ink
        config.cornerStyle = .large
        config.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 12, bottom: 14, trailing: 12)
        var text = AttributedString(title)
        text.font = .systemFont(ofSize: 15, weight: .heavy)
        config.attributedTitle = text
        let button = UIButton(configuration: config)
        button.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return button
    }
}
