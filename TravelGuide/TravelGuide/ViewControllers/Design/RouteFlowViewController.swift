import UIKit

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
    private var customIDs: [String]?

    private let startMinutes = 15 * 60 + 30 // 해 질 녘 출발

    private let creditLabel = JejuUI.label(size: 13, weight: .semibold, color: .white.withAlphaComponent(0.9))
    private let backgroundMap = RouteMapView(showsTerrain: false)
    private let planBar = UIStackView()
    private let recenterButton = JejuUI.circleButton(symbol: "scope", label: "지도 중심으로")

    override var palette: FlowPalette { isWeather ? .cool : .warm }
    override var trailingButtonSpec: (symbol: String, label: String)? { ("heart", "코스 저장") }
    override var primaryTitle: String { isSaved ? "저장한 코스 보기" : "코스 저장" }
    override var primarySymbol: String? { isSaved ? "arrow.right" : "heart" }

    // MARK: 계산값

    var ids: [String] {
        if let customIDs { return customIDs }
        if isWeather {
            let category = JejuSample.weatherCategories[JejuSample.categoryIndex]
            return Array((plan == "B" ? category.planB : category.planA).prefix(2))
        }
        return JejuSample.routeDraft ?? ["coast", "sunset", "cafe"]
    }

    private var courseTitle: String {
        guard isWeather else { return "애월 맞춤 코스" }
        let category = JejuSample.weatherCategories[JejuSample.categoryIndex].name
        let sky = JejuSample.weatherPreviews[JejuSample.weatherIndex].sky
        let alternate = sky == .rain ? "비 오는 날" : sky == .snow ? "눈 오는 날" : "실내 대체"
        return "애월 \(plan == "B" ? alternate : "야외") \(category) 코스"
    }

    private var minutes: Int { JejuSample.totalMinutes(ids: ids, transport: transport) }

    private var course: SavedCourse {
        SavedCourse(key: ([isWeather ? "weather" : "mood", isWeather ? plan : "", transport] + ids).joined(separator: ":"),
                    title: courseTitle + (isWeather ? " · 플랜 \(plan)" : ""),
                    mode: isWeather ? "weather" : "mood", transport: transport, ids: ids)
    }

    private var isSaved: Bool { SavedCourses.contains(course.key) }

    // MARK: 생명주기

    override func viewDidLoad() {
        super.viewDidLoad()
        backgroundImageView.image = UIImage(named: "ArtTerrain")

        // 제목, 위치 순서로 보여 주려고 순서를 바꾼다.
        titleStack.removeArrangedSubview(eyebrowLabel)
        eyebrowLabel.removeFromSuperview()
        creditLabel.translatesAutoresizingMaskIntoConstraints = false
        titleStack.addArrangedSubview(creditLabel)
        titleLabel.font = .systemFont(ofSize: 34, weight: .heavy)

        if isWeather { buildPlanBar() }
        buildMap()
        refresh()
    }

    private func buildPlanBar() {
        planBar.axis = .horizontal
        planBar.spacing = 4
        planBar.distribution = .fillEqually
        planBar.isLayoutMarginsRelativeArrangement = true
        planBar.layoutMargins = UIEdgeInsets(top: 4, left: 4, bottom: 4, right: 4)
        planBar.backgroundColor = UIColor(hex: 0x1B2530, alpha: 0.78)
        planBar.layer.cornerRadius = 14
        planBar.translatesAutoresizingMaskIntoConstraints = false
        titleStack.insertArrangedSubview(planBar, at: 0)
        titleStack.setCustomSpacing(12, after: planBar)
        planBar.widthAnchor.constraint(equalToConstant: 168).isActive = true
        planBar.heightAnchor.constraint(equalToConstant: 46).isActive = true
        rebuildPlanBar()
    }

    private func rebuildPlanBar() {
        planBar.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for key in ["A", "B"] {
            let button = OptionButton(title: "플랜 \(key)", palette: .cool, height: 38)
            button.isSelected = plan == key
            button.addAction(UIAction { [weak self] _ in self?.selectPlan(key) }, for: .touchUpInside)
            planBar.addArrangedSubview(button)
        }
    }

    private func buildMap() {
        backgroundMap.lineColor = isWeather ? UIColor(hex: 0x9BBFFF) : UIColor(hex: 0xE8731F)
        backgroundMap.pinColor = isWeather ? UIColor(hex: 0x9BBFFF) : UIColor(hex: 0xF29A55)
        backgroundContainer.insertSubview(backgroundMap, aboveSubview: backgroundImageView)
        view.insertSubview(recenterButton, belowSubview: sheet)
        let guide = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            backgroundMap.topAnchor.constraint(equalTo: guide.topAnchor, constant: 200),
            backgroundMap.bottomAnchor.constraint(equalTo: guide.bottomAnchor, constant: -150),
            backgroundMap.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            backgroundMap.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            recenterButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            recenterButton.bottomAnchor.constraint(equalTo: sheet.topAnchor, constant: -14),
        ])
    }

    // MARK: 갱신

    func selectPlan(_ key: String) {
        guard plan != key else { return }
        plan = key
        customIDs = nil
        if isWeather { rebuildPlanBar() }
        refresh()
    }

    override func updateHeading(_ heading: String) {
        super.updateHeading(heading)
        guard isWeather else { return }
        let next = heading.hasSuffix("B") ? "B" : "A"
        if next != plan { plan = next; customIDs = nil }
        if isViewLoaded { rebuildPlanBar(); refresh() }
    }

    /// 전체 화면 요소를 현재 선택에 맞춰 다시 그린다.
    func refresh() {
        titleLabel.text = courseTitle
        creditLabel.text = "애월 · 시연 경로"
        backgroundMap.stops = ids.map { JejuSample.place($0) }
        backgroundMap.transport = transport
        updateSavedButton()
        reloadSheet()
    }

    private func updateSavedButton() {
        var config = trailingButton.configuration
        config?.image = UIImage(systemName: isSaved ? "heart.fill" : "heart",
                                withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .bold))
        trailingButton.configuration = config
        trailingButton.accessibilityLabel = isSaved ? "저장한 코스 보기" : "코스 저장"
    }

    // MARK: 동작

    func toggleSaved() {
        SavedCourses.toggle(course)
        refresh()
    }

    override func trailingTapped() { toggleSaved() }

    override func primaryTapped() {
        if isSaved { go(savedSegue) } else { toggleSaved() }
    }

    override func sheetStateChanged(_ expanded: Bool) {
        super.sheetStateChanged(expanded)
        recenterButton.alpha = expanded ? 0 : 1
    }

    // MARK: 시트 내용

    override func buildSheetContent() -> [UIView] {
        var views: [UIView] = []
        if isWeather {
            views.append(weatherHeader())
            views.append(planSegment())
        } else {
            views.append(JejuUI.label(courseTitle, size: 28, weight: .heavy, color: palette.ink, lines: 0))
        }
        views.append(embeddedMap())
        views.append(transportRow())
        views.append(timingBox())
        if !isWeather, ids.contains("sunset") {
            views.append(JejuUI.stack(.horizontal, spacing: 0, [
                PaddedLabel(text: "☀ 노을 17:28", size: 14, weight: .heavy, color: UIColor(hex: 0x8F3C14), background: UIColor(hex: 0xFFE3CF)), UIView(),
            ]))
        }
        let schedule = JejuSample.schedule(ids: ids, transport: transport, start: startMinutes)
        views.append(contentsOf: schedule.enumerated().map { waypointRow(index: $0.offset, stop: $0.element) })
        if isWeather { views.append(addPlaceButton()) }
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
        let map = RouteMapView(showsTerrain: true)
        map.layer.cornerRadius = 18
        map.lineColor = backgroundMap.lineColor
        map.pinColor = backgroundMap.pinColor
        map.transport = transport
        map.stops = ids.map { JejuSample.place($0) }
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

    private func timingBox() -> UIView {
        let box = UIView()
        box.backgroundColor = isWeather ? palette.option : UIColor(hex: 0xE3F1F0)
        box.layer.cornerRadius = 12
        box.layer.borderWidth = 1
        box.layer.borderColor = palette.line.cgColor
        let label = JejuUI.label("\(transport) · 이동 약 \(minutes)분", size: 15, weight: .heavy, color: palette.ink)
        box.addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: box.topAnchor, constant: 12),
            label.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -12),
            label.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12),
            label.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
        ])
        return box
    }

    private func waypointRow(index: Int, stop: JejuSample.Stop) -> UIView {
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

        let remove = UIButton(type: .system)
        remove.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)), for: .normal)
        remove.tintColor = palette.ink
        remove.accessibilityLabel = "\(place.name) 삭제"
        remove.isEnabled = ids.count > 1
        remove.addAction(UIAction { [weak self] _ in self?.removeStop(place.id) }, for: .touchUpInside)

        let content = JejuUI.stack(.horizontal, spacing: 10, [badge, image, text, remove])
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
        row.accessibilityLabel = "\(index + 1)번 \(place.name), \(detail.text?.replacingOccurrences(of: "\n", with: " ") ?? "")"
        return row
    }

    private func removeStop(_ id: String) {
        var next = ids
        next.removeAll { $0 == id }
        guard !next.isEmpty else { return }
        customIDs = next
        refresh()
    }

    private func addPlaceButton() -> UIView {
        var config = UIButton.Configuration.plain()
        config.baseForegroundColor = palette.ink
        var title = AttributedString("＋ 장소 추가")
        title.font = .systemFont(ofSize: 15, weight: .heavy)
        config.attributedTitle = title
        let button = DashedButton(frame: .zero)
        button.configuration = config
        button.dashColor = palette.muted
        button.translatesAutoresizingMaskIntoConstraints = false
        button.heightAnchor.constraint(equalToConstant: 52).isActive = true
        button.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.go(self.moreSegue)
        }, for: .touchUpInside)
        return button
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
