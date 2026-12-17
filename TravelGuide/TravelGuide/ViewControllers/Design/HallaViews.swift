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

    /// 목록에서는 출발 예정 시각을 기준으로 통제 시각까지의 여유를 표시한다.
    static func courseStatus(_ planner: HallaPlanner, course: HallaCourse) -> (text: String, tone: Tone) {
        let entry = planner.entry(for: course)
        let gate = course.checkpointName.map { "\($0) 통과" } ?? "입산"
        let deadline = "\(gate) 마감 \(entry.gate)"
        if entry.early { return ("입산 시작 전 · \(course.access.opensAt)부터 입산", .closed) }
        if entry.afterCutoff { return ("\(deadline) · 마감 후 도착 예정", .closed) }
        if entry.lateDescent, let point = course.descent {
            let cutoff = course.descentTime(point, in: course.season(on: planner.date))
            return ("\(point.name) 하산 마감 \(cutoff) · 마감 후 도착 예정", .tight)
        }
        guard let left = entry.left else { return (deadline + " · 도착 시각 확인 필요", .tight) }
        if left == 0 { return (deadline + " · 마감 시각 도착 예정", .tight) }
        let margin = "\(deadline) · \(HallaPlanner.duration(left)) 여유"
        return left <= 60 ? (margin, .tight) : ("✓ " + margin, .ok)
    }

    /// 선택한 출발 시각을 카탈로그의 계절별 통제 시각과 비교한다.
    static func entryBanners(_ planner: HallaPlanner, course: HallaCourse) -> UIView {
        let entry = planner.entry(for: course)
        let season = course.season(on: planner.date)
        let cutoff = course.checkpointName == nil ? "입산 마감" : "\(entry.gateName) 통과 마감"
        var lines: [(String, Tone)] = []
        if entry.early {
            lines.append(("입산 시작 전 · \(course.access.opensAt)부터 입산", .closed))
        } else if entry.afterCutoff {
            lines.append(("선택한 출발 시각으로는 \(cutoff) \(entry.gate) 이후 도착", .closed))
        } else if let left = entry.left, left <= 60 {
            lines.append(("\(cutoff) \(entry.gate) · 예상 시간 기준 \(HallaPlanner.duration(left)) 여유", .tight))
        } else {
            lines.append(("\(season.name) · 입산 시작 \(course.access.opensAt) · \(cutoff) \(entry.gate)", .ok))
        }
        if let cutoff = course.access.southWallCutoff {
            lines.append(("\(cutoff.name) 통과 마감 \(course.descentTime(cutoff, in: season))", .ok))
        }
        for point in course.access.descentPoints {
            let time = course.descentTime(point, in: season)
            if entry.lateDescent, point.name == course.descent?.name, let estimate = entry.descentEstimate {
                lines.append(("\(point.name) 예상 도착 \(estimate) · 하산 시작 마감 \(time)", .tight))
            } else {
                lines.append(("\(point.name) 하산 시작 마감 \(time)", .ok))
            }
        }
        return JejuUI.stack(.vertical, spacing: 6, lines.map { banner($0.0, tone: $0.1) })
    }
}

extension HallaCourse {
    /// 장소 데이터에서 확인된 지도 위치만 표시한다.
    var mapStops: [(title: String, coordinate: CLLocationCoordinate2D)] {
        [(name, place.coordinate)]
    }
}

/// 코스 카드를 눌렀을 때 뜨는 미리보기. 코스를 선택하거나 현재 일정과 함께 저장한다.
final class HallaCoursePreviewViewController: UIViewController {
    private let course: HallaCourse
    private let planner: HallaPlanner
    private let palette: FlowPalette
    private let onChoose: () -> Void

    private let record: SavedCourse
    private let onSave: () -> Void
    private var photoTask: Task<Void, Never>?

    @IBOutlet private weak var panel: UIView!
    @IBOutlet private weak var heading: UILabel!
    @IBOutlet private weak var closeButton: UIButton!
    @IBOutlet private weak var photo: UIImageView!
    @IBOutlet private weak var facts: UILabel!
    @IBOutlet private weak var reservation: UILabel!
    @IBOutlet private weak var guide: UIStackView!
    @IBOutlet private weak var guideText: UILabel!
    @IBOutlet private weak var saveButton: UIButton!
    @IBOutlet private weak var details: UIStackView!
    @IBOutlet private weak var chooseButton: UIButton!

    init?(coder: NSCoder, course: HallaCourse, planner: HallaPlanner, palette: FlowPalette,
          record: SavedCourse, onSave: @escaping () -> Void, onChoose: @escaping () -> Void) {
        self.course = course
        self.planner = planner
        self.palette = palette
        self.record = record
        self.onSave = onSave
        self.onChoose = onChoose
        super.init(coder: coder)
    }

    required init?(coder: NSCoder) { fatalError("Use the course preview initializer") }

    override func viewDidLoad() {
        super.viewDidLoad()
        panel.backgroundColor = palette.sheet
        panel.layer.cornerRadius = 24
        heading.text = course.name
        heading.textColor = palette.ink
        closeButton.tintColor = palette.ink
        closeButton.layer.cornerRadius = 22
        closeButton.layer.borderWidth = 1
        closeButton.layer.borderColor = palette.line.cgColor
        closeButton.accessibilityLabel = "닫기"
        closeButton.addAction(UIAction { [weak self] _ in self?.dismiss(animated: true) }, for: .touchUpInside)
        let feature = course.feature
        photoTask = TravelBackground.showMood([feature.photo], in: photo, fallback: feature.fallback)
        photo.accessibilityLabel = "한라산 등산 테마 예시 이미지"
        photo.layer.cornerRadius = 16
        facts.text = course.type + " · " + course.durationSummary
        facts.textColor = palette.ink
        reservation.text = course.requiresReservation ? "예약 필수" : "예약 불필요"
        reservation.textColor = palette.accent
        reservation.backgroundColor = UIColor(hex: 0xE6EBFF)
        reservation.layer.cornerRadius = 9
        reservation.clipsToBounds = true
        details.insertArrangedSubview(HallaUI.entryBanners(planner, course: course),
                                       at: details.arrangedSubviews.count - 1)
        guide.backgroundColor = UIColor(hex: 0xEAECFF)
        guide.layer.cornerRadius = 14
        guideText.textColor = UIColor(hex: 0x41476B)
        guideText.attributedText = courseGuide()

        JejuUI.stylePlaceButton(chooseButton, title: "이 코스로 가기", primary: true, symbol: "arrow.right")
        chooseButton.accessibilityHint = "이 탐방로를 현재 코스로 선택합니다."
        updateSaveButton()
        saveButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            SavedCourses.save(record, from: self) { [weak self] in
                self?.updateSaveButton()
                self?.onSave()
                UIAccessibility.post(notification: .announcement, argument: "코스를 저장했어요")
            }
        }, for: .touchUpInside)
        chooseButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            dismiss(animated: true, completion: onChoose)
        }, for: .touchUpInside)
    }

    private func courseGuide() -> NSAttributedString {
        let route = planner.stages(for: course).dropLast().map(\.name).joined(separator: " → ")
        let season = course.season(on: planner.date)
        let deadline = course.checkpointName.map { "\($0) 통과 마감" } ?? "입산 마감"
        let booking = course.requiresReservation
            ? "한라산탐방 예약시스템에서 미리 예약하고 당일 통제 여부를 확인해 주세요."
            : "예약 없이 이용할 수 있어요. 출발 전 한라산탐방 예약시스템에서 당일 통제 여부를 확인해 주세요."
        let rows = [
            ("탐방 경로", route),
            ("출발지", course.place.address),
            ("\(season.name) 입산", "\(course.access.opensAt)부터 입산 · \(deadline) \(course.cutoff(in: season))"),
            ("이용 안내", booking)
        ]
        let result = NSMutableAttributedString(string: "")
        for (title, value) in rows {
            if result.length > 0 { result.append(NSAttributedString(string: "\n")) }
            result.append(NSAttributedString(string: title + "  ", attributes: [.font: UIFont.boldSystemFont(ofSize: 13)]))
            result.append(NSAttributedString(string: value, attributes: [.font: UIFont.systemFont(ofSize: 13)]))
        }
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 3
        style.paragraphSpacing = 6
        result.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: result.length))
        return result
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        photoTask?.cancel()
    }

    private func updateSaveButton() {
        let saved = SavedCourses.match(record) != nil
        JejuUI.stylePlaceButton(saveButton, title: saved ? "저장됨" : "저장", primary: false, symbol: "heart.fill")
        saveButton.configuration?.baseForegroundColor = UIColor(light: UIColor(hex: 0xB43C35), dark: UIColor(hex: 0xFF958D))
        saveButton.isEnabled = !saved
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
    static func resolve(_ key: String) -> HallaExtra? {
        if key.hasPrefix("fac:") {
            // 이전 버전의 시연 목록 순번은 실제 장소 ID로 매핑할 수 없다.
            return HallaExtra(title: "이전 버전에 추가한 장소", label: "장소 다시 선택 필요", image: nil)
        }
        guard let entry = PlaceEntry.find(key) else { return nil }
        return HallaExtra(title: entry.title, label: entry.filter, image: entry.image)
    }
}

/// 한라산 추천 장소와 주변 시설에 공통으로 쓰는 산행 전후 편집 동작.
struct HallaPlaceAction {
    enum Position { case before, after }
    let current: Position?
    let onChange: (Position?) -> Void
}

extension RecommendationViewController {
    func choosePosition(for place: Place, action: HallaPlaceAction) {
        func finish(_ position: HallaPlaceAction.Position?) {
            dismiss(animated: true) { action.onChange(position) }
        }
        if action.current != nil {
            finish(nil)
            return
        }
        let choice = UIAlertController(title: "코스에 담기", message: place.name, preferredStyle: .alert)
        choice.addAction(UIAlertAction(title: "산행 전", style: .default) { _ in finish(.before) })
        choice.addAction(UIAlertAction(title: "하산 후", style: .default) { _ in finish(.after) })
        choice.addAction(UIAlertAction(title: "취소", style: .cancel))
        present(choice, animated: true)
    }
}
