import UIKit
import MapKit

/// 코스 화면의 공통 구현. 지도, 이동수단, 경유지 목록을 보여 주고 코스를 저장한다.
/// `LocalCourseViewController`(로컬 무드)와 `WeatherCourseViewController`(날씨 플랜 A/B)가 상속한다.
class RouteFlowViewController: ImmersiveFlowViewController {
    // MARK: 하위 클래스가 정하는 값

    var isWeather: Bool { false }
    var detailSegue: String { "" }
    var savedSegue: String { "" }
    var moreSegue: String { "" }

    // MARK: 상태

    var plan = "A"
    var transport = "자동차"
    private(set) var selectedPlaceIDs: [String]?
    private var showsPlaceOptions = false

    private let startMinutes = 15 * 60 + 30 // 해 질 녘 출발

    @IBOutlet private weak var creditLabel: UILabel!
    @IBOutlet private weak var backgroundMap: CourseMapView!
    /// 플랜 A/B 선택 막대. 날씨 코스 화면에만 있다.
    @IBOutlet private weak var planBar: UIStackView?
    @IBOutlet private weak var recenterButton: UIButton!

    override var palette: FlowPalette { isWeather ? .cool : .warm }
    override var trailingButtonSpec: (symbol: String, label: String)? { ("heart", "저장한 코스 보기") }
    override var primaryTitle: String { isSaved ? "저장 해제" : "코스 저장" }
    override var primarySymbol: String? { isSaved ? "heart.slash" : "heart" }

    // MARK: 계산값

    var ids: [String] {
        if let selectedPlaceIDs { return selectedPlaceIDs }
        if isWeather {
            let category = JejuSample.weatherCategories[JejuSample.categoryIndex]
            return Array((plan == "B" ? category.planB : category.planA).prefix(2))
        }
        return ["coast", "sunset", "cafe"]
    }

    private var courseTitle: String {
        guard isWeather else { return "애월 맞춤 코스" }
        let category = JejuSample.weatherCategories[JejuSample.categoryIndex].name
        let sky = JejuSample.weatherPreviews[JejuSample.weatherIndex].sky
        let alternate = sky == .rain ? "비 오는 날" : sky == .snow ? "눈 오는 날" : "실내 대체"
        return "애월 \(plan == "B" ? alternate : "야외") \(category) 코스"
    }

    private var course: SavedCourse {
        SavedCourse(key: ([isWeather ? "weather" : "mood", isWeather ? plan : "", transport] + ids).joined(separator: ":"),
                    title: courseTitle + (isWeather ? " · 플랜 \(plan)" : ""),
                    mode: isWeather ? "weather" : "mood", transport: transport, ids: ids)
    }

    private var isSaved: Bool { SavedCourses.contains(course.key) }

    // MARK: 생명주기

    override func viewDidLoad() {
        super.viewDidLoad()
        recenterButton.accessibilityLabel = "지도 중심으로"
        recenterButton.addAction(UIAction { [weak self] _ in self?.backgroundMap.recenterOnCourse() }, for: .touchUpInside)
        rebuildPlanBar()
        refresh()
    }

    private func rebuildPlanBar() {
        guard let planBar else { return }
        planBar.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for key in ["A", "B"] {
            let button = OptionButton(title: "플랜 \(key)", palette: .cool, height: 38)
            button.isSelected = plan == key
            button.addAction(UIAction { [weak self] _ in self?.selectPlan(key) }, for: .touchUpInside)
            planBar.addArrangedSubview(button)
        }
    }

    // MARK: 갱신

    func selectPlan(_ key: String) {
        guard plan != key else { return }
        plan = key
        selectedPlaceIDs = nil
        rebuildPlanBar()
        refresh()
    }

    override func updateHeading(_ heading: String) {
        super.updateHeading(heading)
        guard isWeather else { return }
        let next = heading.hasSuffix("B") ? "B" : "A"
        if next != plan { plan = next; selectedPlaceIDs = nil }
        if isViewLoaded { rebuildPlanBar(); refresh() }
    }

    func replacePlaceIDs(with ids: [String]) {
        selectedPlaceIDs = ids
        if isViewLoaded { refresh() }
    }

    /// 전체 화면 요소를 현재 선택에 맞춰 다시 그린다.
    func refresh() {
        titleLabel.text = courseTitle
        creditLabel.text = "애월 · 시연 경로"
        backgroundMap.showCourse(ids.map { JejuSample.place($0) })
        updateSavedButton()
        reloadSheet()
    }

    private func updateSavedButton() {
        var config = trailingButton.configuration
        config?.image = UIImage(systemName: isSaved ? "heart.fill" : "heart",
                                withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .bold))
        trailingButton.configuration = config
        trailingButton.accessibilityLabel = "저장한 코스 보기"
    }

    // MARK: 동작

    func toggleSaved() {
        SavedCourses.toggle(course)
        refresh()
    }

    /// 상단 하트는 저장 여부와 관계없이 저장 화면으로 이동한다. 저장은 시트의 버튼으로 한다.
    override func trailingTapped() { openSavedTab() }

    override func primaryTapped() {
        toggleSaved() // 저장되어 있으면 해제하고, 아니면 저장한다.
    }

    override func sheetStateChanged(_ expanded: Bool) {
        super.sheetStateChanged(expanded)
        recenterButton.alpha = expanded ? 0 : 1
    }

    // MARK: 시트 내용

    override func buildSheetContent() -> [UIView] {
        let schedule = JejuSample.schedule(ids: ids, transport: transport, start: startMinutes)
        let day = OpeningHoursWarning.jejuCalendar.startOfDay(for: .now)
        var views: [UIView] = []
        if isWeather {
            views.append(weatherHeader())
            views.append(planSegment())
        } else {
            views.append(JejuUI.label(courseTitle, size: 28, weight: .heavy, color: palette.ink, lines: 0))
        }
        views.append(embeddedMap())
        views.append(transportRow())
        views.append(timingBox(travelMinutes: schedule.travelMinutes))
        if !isWeather, ids.contains("sunset") {
            views.append(JejuUI.stack(.horizontal, spacing: 0, [
                PaddedLabel(text: "☀ 노을 17:28", size: 14, weight: .heavy, color: UIColor(hex: 0x8F3C14), background: UIColor(hex: 0xFFE3CF)), UIView(),
            ]))
        }
        if !isWeather {
            views.append(JejuUI.label("시연 운영시간 기준", size: 12, color: palette.muted))
        }
        for (index, stop) in schedule.stops.enumerated() {
            let arrival = day.addingTimeInterval(TimeInterval(stop.arrive) * 60)
            let departure = arrival.addingTimeInterval(TimeInterval(stop.stay) * 60)
            let warning = isWeather ? nil : OpeningHoursWarning.evaluate(
                JejuSample.openingHours[stop.place.id], arrival: arrival, departure: departure
            )
            views.append(waypointRow(index: index, stop: stop, warning: warning))
        }
        views.append(addPlaceButton())
        if showsPlaceOptions { views.append(placeOptions()) }
        return views
    }

    private func weatherHeader() -> UIView {
        let back = UIButton(type: .system)
        back.setImage(UIImage(systemName: "chevron.left", withConfiguration: UIImage.SymbolConfiguration(weight: .bold)), for: .normal)
        back.tintColor = palette.ink
        back.accessibilityLabel = "추천 화면으로 돌아가기"
        back.addAction(UIAction { [weak self] _ in self?.goBack() }, for: .touchUpInside)
        let title = JejuUI.label(plan == "B" ? "대체 코스" : "기본 코스", size: 18, weight: .heavy, color: palette.ink)
        title.textAlignment = .center
        let heart = UIButton(type: .system)
        heart.setImage(UIImage(systemName: isSaved ? "heart.fill" : "heart", withConfiguration: UIImage.SymbolConfiguration(weight: .bold)), for: .normal)
        heart.tintColor = palette.ink
        heart.accessibilityLabel = isSaved ? "저장한 코스 보기" : "코스 저장"
        heart.addAction(UIAction { [weak self] _ in self?.toggleSaved() }, for: .touchUpInside)
        for button in [back, heart] {
            button.translatesAutoresizingMaskIntoConstraints = false
            button.widthAnchor.constraint(equalToConstant: 44).isActive = true
            button.heightAnchor.constraint(equalToConstant: 44).isActive = true
        }
        return JejuUI.stack(.horizontal, spacing: 0, [back, title, heart])
    }

    private func planSegment() -> UIView {
        let buttons = ["A", "B"].map { key in
            let button = OptionButton(title: "플랜 \(key)", palette: palette, height: 44)
            button.isSelected = plan == key
            button.addAction(UIAction { [weak self] _ in self?.selectPlan(key) }, for: .touchUpInside)
            return button
        }
        return JejuUI.stack(.horizontal, spacing: 6, buttons).distributed()
    }

    private func embeddedMap() -> UIView {
        let map = CourseMapView()
        map.layer.cornerRadius = 18
        map.clipsToBounds = true
        map.showCourse(ids.map { JejuSample.place($0) })
        map.heightAnchor.constraint(equalToConstant: 210).isActive = true
        return map
    }

    private func transportRow() -> UIView {
        let buttons = JejuSample.transports.map { item in
            let button = OptionButton(title: item.name, palette: palette, height: 44)
            button.isSelected = transport == item.name
            button.addAction(UIAction { [weak self] _ in
                self?.transport = item.name
                self?.refresh()
            }, for: .touchUpInside)
            return button
        }
        return JejuUI.stack(.horizontal, spacing: 6, buttons).distributed()
    }

    private func timingBox(travelMinutes: Int) -> UIView {
        let box = UIView()
        box.backgroundColor = isWeather ? palette.option : UIColor(hex: 0xE3F1F0)
        box.layer.cornerRadius = 12
        box.layer.borderWidth = 1
        box.layer.borderColor = palette.line.cgColor
        let label = JejuUI.label("\(transport) · 이동 약 \(travelMinutes)분", size: 15, weight: .heavy, color: palette.ink)
        box.addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: box.topAnchor, constant: 12),
            label.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -12),
            label.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12),
            label.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
        ])
        return box
    }

    private func waypointRow(index: Int, stop: JejuSample.Stop, warning: OpeningHoursWarning?) -> UIView {
        let place = stop.place
        let row = UIControl()
        row.backgroundColor = isWeather ? palette.option : UIColor(hex: 0xE3F1F0)
        row.layer.cornerRadius = 16
        row.layer.borderWidth = 1
        row.layer.borderColor = palette.line.cgColor
        row.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.go(self.detailSegue)
        }, for: .touchUpInside)

        let badge = JejuUI.label("\(index + 1)", size: 14, weight: .heavy, color: isWeather ? palette.ink : UIColor(hex: 0x8F3C14))
        badge.textAlignment = .center
        badge.backgroundColor = isWeather ? palette.accent : UIColor(hex: 0xFFE3CF)
        badge.layer.cornerRadius = 14
        badge.layer.borderWidth = 1.5
        badge.layer.borderColor = (isWeather ? palette.accent : UIColor(hex: 0xB84A14)).cgColor
        badge.clipsToBounds = true

        let image = UIImageView(image: place.image)
        image.contentMode = .scaleAspectFill
        image.clipsToBounds = true
        image.layer.cornerRadius = 8
        image.translatesAutoresizingMaskIntoConstraints = false

        let name = JejuUI.label(place.name, size: 16, weight: .heavy, color: palette.ink)
        var nameViews: [UIView] = [name]
        if let benefit = place.benefit {
            nameViews.append(JejuUI.label("● \(benefit.label)", size: 12, weight: .heavy, color: UIColor(hex: 0x2F7A2B)))
        }
        nameViews.append(UIView())
        let nameRow = JejuUI.stack(.horizontal, spacing: 6, nameViews)
        let from = index == 0 ? "출발지점" : "이전 장소"
        let detail = JejuUI.label("\(from)에서 이동 약 \(stop.travel)분 · 체류 \(stop.stay)분\n(도착예상시간 \(JejuSample.clockText(stop.arrive)) ~ \(JejuSample.clockText(stop.arrive + stop.stay)))",
                                  size: 12, color: palette.muted, lines: 0)
        let text = JejuUI.stack(.vertical, spacing: 3, [nameRow, detail])
        if let warning {
            let color = warning == .unverified ? palette.muted : UIColor(hex: 0x8F3C14)
            text.addArrangedSubview(JejuUI.label(warning.rawValue, size: 12, weight: .bold, color: color, lines: 0))
        }

        let remove = UIButton(type: .system)
        remove.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)), for: .normal)
        remove.tintColor = palette.ink
        remove.accessibilityLabel = "\(place.name) 삭제"
        remove.isEnabled = ids.count > 1
        remove.addAction(UIAction { [weak self] _ in self?.removeStop(place.id) }, for: .touchUpInside)

        var columns: [UIView] = [badge, image, text]
        if !isWeather, ids.count > 1 {
            columns.append(reorderHandle(for: place, at: index, on: row))
        }
        columns.append(remove)
        let content = JejuUI.stack(.horizontal, spacing: 10, columns)
        content.alignment = .center
        content.isUserInteractionEnabled = true
        row.addSubview(content)
        NSLayoutConstraint.activate([
            badge.widthAnchor.constraint(equalToConstant: 28), badge.heightAnchor.constraint(equalToConstant: 28),
            image.widthAnchor.constraint(equalToConstant: 64), image.heightAnchor.constraint(equalToConstant: 52),
            remove.widthAnchor.constraint(equalToConstant: 36), remove.heightAnchor.constraint(equalToConstant: 44),
            content.topAnchor.constraint(equalTo: row.topAnchor, constant: 10),
            content.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -10),
            content.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 10),
            content.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -4),
        ])
        var accessibilityText = "\(index + 1)번 \(place.name), \(detail.text?.replacingOccurrences(of: "\n", with: " ") ?? "")"
        if let warning { accessibilityText += ", \(warning.rawValue)" }
        row.accessibilityLabel = accessibilityText
        return row
    }

    private func removeStop(_ id: String) {
        var next = ids
        next.removeAll { $0 == id }
        guard !next.isEmpty else { return }
        replacePlaceIDs(with: next)
    }

    private func reorderHandle(for place: JejuPlace, at index: Int, on row: UIControl) -> UIView {
        let handle = UIImageView(image: UIImage(systemName: "line.3.horizontal"))
        handle.contentMode = .center
        handle.tintColor = palette.ink
        handle.isUserInteractionEnabled = true
        handle.isAccessibilityElement = true
        handle.accessibilityLabel = "\(place.name) 순서 변경"
        handle.tag = index
        handle.translatesAutoresizingMaskIntoConstraints = false
        handle.widthAnchor.constraint(equalToConstant: 44).isActive = true
        handle.heightAnchor.constraint(equalToConstant: 44).isActive = true

        let moves = [(index - 1, "한 순서 앞으로 이동"), (index + 1, "한 순서 뒤로 이동")]
        handle.accessibilityCustomActions = moves.compactMap { destination, title in
            guard ids.indices.contains(destination) else { return nil }
            return UIAccessibilityCustomAction(name: title) { [weak self] _ in
                self?.movePlace(place.id, to: destination) ?? false
            }
        }

        let drag = UIDragInteraction(delegate: self)
        drag.isEnabled = true
        handle.addInteraction(drag)
        row.tag = index
        row.addInteraction(UIDropInteraction(delegate: self))
        return handle
    }

    @discardableResult
    private func movePlace(_ id: String, to destination: Int) -> Bool {
        var next = ids
        guard let origin = next.firstIndex(of: id), next.indices.contains(destination), origin != destination else { return false }
        next.remove(at: origin)
        next.insert(id, at: destination)
        replacePlaceIDs(with: next)
        return true
    }

    private func addPlaceButton() -> UIView {
        var config = UIButton.Configuration.plain()
        config.baseForegroundColor = palette.ink
        var title = AttributedString(showsPlaceOptions ? "장소 추가 닫기" : "＋ 장소 추가")
        title.font = .systemFont(ofSize: 15, weight: .heavy)
        config.attributedTitle = title
        let button = DashedButton(frame: .zero)
        button.configuration = config
        button.dashColor = palette.muted
        button.translatesAutoresizingMaskIntoConstraints = false
        button.heightAnchor.constraint(equalToConstant: 52).isActive = true
        button.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            if self.isWeather {
                self.go(self.moreSegue)
            } else {
                self.showsPlaceOptions.toggle()
                self.reloadSheet()
            }
        }, for: .touchUpInside)
        return button
    }

    private func placeOptions() -> UIView {
        let available = JejuSample.rankedPlaces(active: false).filter { !ids.contains($0) }
        let buttons = available.map { id in
            let button = OptionButton(title: JejuSample.place(id).name, palette: palette, height: 44)
            button.addAction(UIAction { [weak self] _ in
                guard let self, !self.ids.contains(id) else { return }
                self.replacePlaceIDs(with: self.ids + [id])
            }, for: .touchUpInside)
            return button
        }
        let hint = available.isEmpty ? "추가할 장소가 없어요" : "추가할 장소"
        let heading = JejuUI.label(hint, size: 14, weight: .bold, color: palette.muted)
        return JejuUI.stack(.vertical, spacing: 8, [heading] + buttons)
    }
}

extension RouteFlowViewController: UIDragInteractionDelegate, UIDropInteractionDelegate {
    func dragInteraction(_ interaction: UIDragInteraction, itemsForBeginning session: UIDragSession) -> [UIDragItem] {
        guard let index = interaction.view?.tag, ids.indices.contains(index) else { return [] }
        let id = ids[index]
        let item = UIDragItem(itemProvider: NSItemProvider(object: id as NSString))
        item.localObject = id
        session.localContext = self
        return [item]
    }

    func dragInteraction(_ interaction: UIDragInteraction, sessionIsRestrictedToDraggingApplication session: UIDragSession) -> Bool {
        true
    }

    func dropInteraction(_ interaction: UIDropInteraction, canHandle session: UIDropSession) -> Bool {
        (session.localDragSession?.localContext as? RouteFlowViewController) === self
    }

    func dropInteraction(_ interaction: UIDropInteraction, sessionDidUpdate session: UIDropSession) -> UIDropProposal {
        UIDropProposal(operation: .move)
    }

    func dropInteraction(_ interaction: UIDropInteraction, performDrop session: UIDropSession) {
        guard dropInteraction(interaction, canHandle: session),
              let id = session.items.first?.localObject as? String,
              let destination = interaction.view?.tag else { return }
        movePlace(id, to: destination)
    }
}

/// 점선 테두리 버튼.
final class DashedButton: UIButton {
    var dashColor: UIColor = .gray { didSet { dashed.strokeColor = dashColor.cgColor } }
    private let dashed = CAShapeLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setUpDash()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setUpDash() {
        dashed.fillColor = nil
        dashed.lineDashPattern = [6, 4]
        dashed.lineWidth = 1.5
        layer.addSublayer(dashed)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        dashed.path = UIBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), cornerRadius: 14).cgPath
    }
}

/// 발견 탭에서 이어지는 로컬 무드 코스.
final class LocalCourseViewController: RouteFlowViewController {
    override var isWeather: Bool { false }
    override var detailSegue: String { "COU-VC-001-button-1-segue" }
    override var moreSegue: String { "COU-VC-001-button-2-segue" }
    override var savedSegue: String { "COU-VC-001-button-3-segue" }
}

/// 날씨 지도에서 이어지는 플랜 A/B 코스.
final class WeatherCourseViewController: RouteFlowViewController {
    override var isWeather: Bool { true }
    override var detailSegue: String { "COU-VC-002-button-3-segue" }
    override var moreSegue: String { "COU-VC-002-button-3-segue" }
    override var savedSegue: String { "COU-VC-002-button-4-segue" }
}
