import UIKit
import MapKit

/// 한라산 코스 화면(`hcourse`). 고른 코스의 지도와 4단계 일정을 보여 주고, 출발 시각과 코스를 바꿀 수 있다.
final class HallasanCourseViewController: ImmersiveFlowViewController {
    private let data: HallaDataSource = DemoHallaData()
    private var planner: HallaPlanner

    @IBOutlet private weak var creditLabel: UILabel!
    @IBOutlet private weak var backgroundMap: CourseMapView!
    @IBOutlet private weak var recenterButton: UIButton!

    required init?(coder: NSCoder) {
        planner = HallaPlanner(data: DemoHallaData(), goal: HallaSelection.goal, startHour: HallaSelection.startHour)
        super.init(coder: coder)
    }

    override var palette: FlowPalette { .warm }
    override var showsSheetTabBar: Bool { false }
    override var trailingButtonSpec: (symbol: String, label: String)? { ("heart", "저장한 코스 보기") }
    override var primaryTitle: String {
        if let original { return original.halla == savedCourse.halla ? "저장한 코스 보기" : "수정 내용 저장" }
        return isSaved ? "저장 해제" : "코스 저장"
    }
    override var primarySymbol: String? { original != nil ? "checkmark" : isSaved ? "heart.slash" : "heart" }

    private var original: SavedCourse?
    private var editorExpanded: Bool?
    private var picked: String?
    private var localBefore: [String] = []
    private var localAfter: [String] = []
    private var beforeIDs: [String] {
        get { original == nil ? HallaSelection.before : localBefore }
        set { if original == nil { HallaSelection.before = newValue } else { localBefore = newValue } }
    }
    private var afterIDs: [String] {
        get { original == nil ? HallaSelection.after : localAfter }
        set { if original == nil { HallaSelection.after = newValue } else { localAfter = newValue } }
    }

    func restore(_ saved: SavedCourse, departing: Bool) {
        guard let halla = saved.halla else { return }
        original = saved
        picked = halla.courseID
        localBefore = halla.before
        localAfter = halla.after
        let start = departing ? SavedCourse.currentMinute : (saved.departureMinutes ?? halla.startHour * 60)
        planner.startHour = start / 60
        planner.startMinute = start % 60
        editorExpanded = !departing
    }

    private var isPickerOpen = false

    private var course: HallaCourse {
        (picked ?? HallaSelection.pickedCourseID).flatMap(planner.course) ?? planner.recommended()
    }

    /// 지금 보고 있는 코스를 저장 목록에 넣을 때 쓰는 값. 코스, 출발 시각, 추가한 장소가 같으면 같은 코스로 본다.
    private var savedCourse: SavedCourse {
        SavedCourse(key: original?.key ?? UUID().uuidString, title: original?.title ?? "한라산 \(course.name)",
                    mode: "hallasan", transport: "도보", ids: [],
                    halla: HallaSaved(courseID: course.id, startHour: planner.startHour, before: beforeIDs, after: afterIDs),
                    savedAt: original?.savedAt, savedArea: original?.savedArea,
                    departureMinutes: planner.startHour * 60 + planner.startMinute)
    }

    private var isSaved: Bool { original != nil || SavedCourses.match(savedCourse) != nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        recenterButton.accessibilityLabel = "지도 중심으로"
        recenterButton.addAction(UIAction { [weak self] _ in self?.backgroundMap.recenterOnCourse() }, for: .touchUpInside)
        refresh()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if original == nil {
            planner.goal = HallaSelection.goal
            planner.startHour = HallaSelection.startHour
        }
        refresh()
        if let editorExpanded {
            setSheetExpanded(editorExpanded, animated: false)
            self.editorExpanded = nil
        }
    }

    override func sheetStateChanged(_ expanded: Bool) {
        super.sheetStateChanged(expanded)
        recenterButton.alpha = expanded ? 0 : 1
    }

    private func refresh() {
        guard isViewLoaded else { return }
        titleLabel.text = course.name
        creditLabel.text = "한라산 · 시연 경로"
        backgroundMap.showStops(course.demoStops)
        updateSavedButton()
        reloadSheet()
    }

    private func updateSavedButton() {
        var config = trailingButton.configuration
        config?.image = UIImage(systemName: isSaved ? "heart.fill" : "heart",
                                withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .bold))
        trailingButton.configuration = config
    }

    /// 상단 하트는 저장 여부와 관계없이 저장 화면으로 이동한다. 저장은 시트의 버튼으로 한다.
    override func trailingTapped() { if original == nil { openSavedTab() } else { goBack() } }

    override func primaryTapped() {
        if let original {
            if original.halla == savedCourse.halla { goBack(); return }
            SavedCourses.save(savedCourse, from: self) { [weak self] in self?.goBack() }
        } else if let saved = SavedCourses.match(savedCourse) {
            JourneyStore.shared.removeCourse(saved)
            refresh()
        } else {
            SavedCourses.save(savedCourse, from: self) { [weak self] in self?.refresh() }
        }
    }

    private func setStart(_ hour: Int) {
        planner.startHour = hour
        planner.startMinute = 0
        if original == nil { HallaSelection.startHour = hour }
        refresh()
    }

    private func choose(_ course: HallaCourse) {
        if original == nil { HallaSelection.pickedCourseID = course.id } else { picked = course.id }
        refresh()
    }

    // MARK: 시트 내용

    override func buildSheetContent() -> [UIView] {
        let current = course
        var views: [UIView] = [
            JejuUI.label(current.name, size: 28, weight: .heavy, color: palette.ink, lines: 0),
            HallaUI.entryBanners(planner, course: current),
            embeddedMap(current),
            JejuUI.label("출발 예정 시각", size: 12, weight: .bold, color: palette.muted),
            startChips(),
        ]
        let before = beforeIDs.filter { HallaExtras.resolve($0) != nil }
        let after = afterIDs.filter { HallaExtras.resolve($0) != nil }
        if !before.isEmpty || !after.isEmpty {
            views.append(JejuUI.label("산행 코스는 고정이에요. 저장한 장소만 산행 전이나 하산 후에 추가하거나 뺄 수 있어요.",
                                      size: 12, color: palette.muted, lines: 0))
        }
        views.append(contentsOf: before.enumerated().map { extraRow(id: $0.element, number: $0.offset + 1, isBefore: true) })
        let stages = planner.stages(for: current)
        views.append(contentsOf: stages.enumerated().map { stageRow(number: before.count + $0.offset + 1, stage: $0.element) })
        views.append(contentsOf: after.enumerated().map {
            extraRow(id: $0.element, number: before.count + stages.count + $0.offset + 1, isBefore: false)
        })
        views.append(addPlaceControl(before: before, after: after))
        views.append(JejuUI.label("다른 코스 고르기", size: 20, weight: .heavy, color: palette.ink))
        let recommended = planner.recommended()
        views.append(contentsOf: data.courses.map { courseCard($0, isRecommended: $0.id == recommended.id, isCurrent: $0.id == current.id) })
        views.append(JejuUI.label("※ 거리와 소요 시간은 대략값이에요. 입산 시각은 한라산탐방 예약시스템 안내(계절별)를 기준으로 했어요.",
                                  size: 12, color: palette.muted, lines: 0))
        return views
    }

    private func embeddedMap(_ course: HallaCourse) -> UIView {
        let map = CourseMapView()
        map.layer.cornerRadius = 18
        map.clipsToBounds = true
        map.showStops(course.demoStops)
        map.heightAnchor.constraint(equalToConstant: 210).isActive = true
        return map
    }

    private func startChips() -> UIView {
        let buttons = HallaPlanner.startHours.map { hour -> UIView in
            let button = OptionButton(title: String(format: "%02d:00", hour), palette: palette)
            button.isSelected = planner.startHour == hour
            button.addAction(UIAction { [weak self] _ in self?.setStart(hour) }, for: .touchUpInside)
            return button
        }
        return JejuUI.stack(.horizontal, spacing: 6, buttons).distributed()
    }

    private func stageRow(number: Int, stage: HallaStage) -> UIView {
        let row = UIView()
        row.backgroundColor = UIColor(hex: 0xE3F1F0)
        row.layer.cornerRadius = 16
        row.layer.borderWidth = 1
        row.layer.borderColor = palette.line.cgColor
        row.isAccessibilityElement = true
        row.accessibilityLabel = "\(number)번 \(stage.name), \(stage.note)"

        let badge = JejuUI.label("\(number)", size: 14, weight: .heavy, color: UIColor(hex: 0x8F3C14))
        badge.textAlignment = .center
        badge.backgroundColor = UIColor(hex: 0xFFE3CF)
        badge.layer.cornerRadius = 14
        badge.layer.borderWidth = 1.5
        badge.layer.borderColor = UIColor(hex: 0xB84A14).cgColor
        badge.clipsToBounds = true

        let image = UIImageView(image: UIImage(named: stage.art))
        image.contentMode = .scaleAspectFill
        image.clipsToBounds = true
        image.layer.cornerRadius = 8
        image.translatesAutoresizingMaskIntoConstraints = false

        let name = JejuUI.label(stage.name, size: 16, weight: .heavy, color: palette.ink, lines: 0)
        let note = JejuUI.label(stage.note, size: 12, color: palette.muted, lines: 0)
        let content = JejuUI.stack(.horizontal, spacing: 10, [badge, image, JejuUI.stack(.vertical, spacing: 3, [name, note])])
        content.alignment = .center
        row.addSubview(content)
        NSLayoutConstraint.activate([
            badge.widthAnchor.constraint(equalToConstant: 28), badge.heightAnchor.constraint(equalToConstant: 28),
            image.widthAnchor.constraint(equalToConstant: 64), image.heightAnchor.constraint(equalToConstant: 52),
            content.topAnchor.constraint(equalTo: row.topAnchor, constant: 10),
            content.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -10),
            content.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 10),
            content.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -10),
        ])
        return row
    }

    // MARK: 산행 전·하산 후 장소

    private func extraRow(id: String, number: Int, isBefore: Bool) -> UIView {
        guard let entry = HallaExtras.resolve(id) else { return UIView() }
        let row = UIView()
        row.backgroundColor = palette.card
        row.layer.cornerRadius = 16
        row.layer.borderWidth = 1
        row.layer.borderColor = palette.line.cgColor

        let badge = JejuUI.label("\(number)", size: 14, weight: .heavy, color: palette.ink)
        badge.textAlignment = .center
        badge.backgroundColor = palette.option
        badge.layer.cornerRadius = 14
        badge.clipsToBounds = true

        let image = UIImageView(image: entry.image)
        image.contentMode = .scaleAspectFill
        image.clipsToBounds = true
        image.layer.cornerRadius = 8
        image.translatesAutoresizingMaskIntoConstraints = false

        let name = JejuUI.label(entry.title, size: 16, weight: .heavy, color: palette.ink, lines: 0)
        let note = JejuUI.label("\(entry.label) · \(isBefore ? "산행 전 방문" : "하산 후 방문")", size: 12, color: palette.muted, lines: 0)

        let remove = UIButton(type: .system)
        remove.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)), for: .normal)
        remove.tintColor = palette.ink
        remove.accessibilityLabel = "\(entry.title) 코스에서 빼기"
        remove.addAction(UIAction { [weak self] _ in
            if isBefore { self?.beforeIDs.removeAll { $0 == id } } else { self?.afterIDs.removeAll { $0 == id } }
            self?.refresh()
        }, for: .touchUpInside)

        let content = JejuUI.stack(.horizontal, spacing: 10, [badge, image, JejuUI.stack(.vertical, spacing: 3, [name, note]), remove])
        content.alignment = .center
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
        return row
    }

    /// 저장한 장소(좋아요)를 산행 전이나 하산 후에 넣는 버튼과 목록.
    private func addPlaceControl(before: [String], after: [String]) -> UIView {
        var config = UIButton.Configuration.plain()
        var title = AttributedString(isPickerOpen ? "저장한 장소 추가 닫기" : "＋ 저장한 장소 추가")
        title.font = .systemFont(ofSize: 15, weight: .heavy)
        config.attributedTitle = title
        config.baseForegroundColor = palette.accent
        config.background.strokeColor = palette.line
        config.background.strokeWidth = 1
        config.cornerStyle = .large
        config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12)
        let toggle = UIButton(configuration: config)
        toggle.addAction(UIAction { [weak self] _ in
            self?.isPickerOpen.toggle()
            self?.reloadSheet()
        }, for: .touchUpInside)
        var views: [UIView] = [toggle]
        guard isPickerOpen else { return JejuUI.stack(.vertical, spacing: 8, views) }

        let used = Set(before + after)
        let candidates = FavoritePlaces.entries.filter { !used.contains($0.id) }
        if candidates.isEmpty {
            views.append(JejuUI.label("추가할 저장 장소가 없어요. 발견에서 ♡를 눌러 장소를 저장해 보세요.", size: 13, color: palette.muted, lines: 0))
        } else {
            views.append(contentsOf: candidates.map(candidateRow))
        }
        return JejuUI.stack(.vertical, spacing: 8, views)
    }

    private func candidateRow(_ entry: PlaceEntry) -> UIView {
        func choice(_ title: String, isBefore: Bool) -> UIButton {
            var config = UIButton.Configuration.filled()
            var text = AttributedString(title)
            text.font = .systemFont(ofSize: 13, weight: .heavy)
            config.attributedTitle = text
            config.baseBackgroundColor = palette.option
            config.baseForegroundColor = palette.ink
            config.cornerStyle = .capsule
            config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12)
            let button = UIButton(configuration: config)
            button.accessibilityLabel = "\(entry.title) \(title)에 추가"
            button.addAction(UIAction { [weak self] _ in
                if isBefore { self?.beforeIDs.append(entry.id) } else { self?.afterIDs.append(entry.id) }
                self?.refresh()
            }, for: .touchUpInside)
            return button
        }
        let name = JejuUI.label(entry.title, size: 15, weight: .heavy, color: palette.ink, lines: 0)
        let note = JejuUI.label(entry.filter, size: 12, color: palette.muted)
        let buttons = JejuUI.stack(.horizontal, spacing: 6, [choice("산행 전", isBefore: true), choice("하산 후", isBefore: false)])
        let row = JejuUI.stack(.horizontal, spacing: 8, [JejuUI.stack(.vertical, spacing: 2, [name, note]), buttons])
        row.alignment = .center
        let box = UIView()
        box.backgroundColor = palette.card
        box.layer.cornerRadius = 14
        box.layer.borderWidth = 1
        box.layer.borderColor = palette.line.cgColor
        box.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: box.topAnchor, constant: 10),
            row.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -10),
            row.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12),
            row.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -10),
        ])
        return box
    }

    // MARK: 다른 코스 고르기

    private func courseCard(_ item: HallaCourse, isRecommended: Bool, isCurrent: Bool) -> UIView {
        let card = UIControl()
        card.backgroundColor = palette.card
        card.layer.cornerRadius = 18
        card.layer.borderWidth = isCurrent ? 2 : 1
        card.layer.borderColor = (isCurrent ? palette.accent : palette.line).cgColor
        card.accessibilityLabel = "\(item.name)\(isRecommended ? ", 추천" : "")\(isCurrent ? ", 선택됨" : "")"
        card.accessibilityTraits = isCurrent ? [.button, .selected] : .button

        let thumb = UIImageView(image: UIImage(named: item.art))
        thumb.contentMode = .scaleAspectFill
        thumb.clipsToBounds = true
        thumb.layer.cornerRadius = 8
        thumb.isUserInteractionEnabled = false
        thumb.translatesAutoresizingMaskIntoConstraints = false
        thumb.widthAnchor.constraint(equalToConstant: 40).isActive = true
        thumb.heightAnchor.constraint(equalToConstant: 40).isActive = true

        let name = JejuUI.label(item.name, size: 17, weight: .heavy, color: palette.ink)
        var headViews: [UIView] = [thumb, name]
        if isRecommended {
            headViews.append(PaddedLabel(text: "추천", size: 11, weight: .heavy, color: UIColor(hex: 0x8F3C14), background: UIColor(hex: 0xFFEBDD)))
        }
        headViews.append(UIView())
        headViews.append(JejuUI.label(HallaUI.levelText(item.level), size: 12, color: palette.muted))
        let head = JejuUI.stack(.horizontal, spacing: 8, headViews)
        head.alignment = .center

        let column = JejuUI.stack(.vertical, spacing: 8, [
            head,
            JejuUI.label(item.summary, size: 13, color: palette.muted, lines: 0),
            HallaUI.tags(for: item, includesType: false),
            HallaUI.entryBanners(planner, course: item),
        ])
        column.isUserInteractionEnabled = false
        card.addSubview(column)
        NSLayoutConstraint.activate([
            column.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            column.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
            column.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            column.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
        ])
        card.addAction(UIAction { [weak self] _ in self?.preview(item) }, for: .touchUpInside)
        return card
    }

    private func preview(_ item: HallaCourse) {
        let controller = HallaCoursePreviewViewController(course: item, planner: planner, palette: palette,
                                                          isChosen: item.id == course.id) { [weak self] in self?.choose(item) }
        present(controller, animated: true)
    }
}
