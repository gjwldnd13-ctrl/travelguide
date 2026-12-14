import UIKit

/// 저장 탭(화면설계서 SC-14). 만든 코스와 좋아요한 장소를 모아 보여 주고, 다시 열어 쓰게 한다.
final class SavedViewController: PageViewController {
    private enum Section: String { case courses, places }

    private static let tabKey = "jejusai-saved-tab"
    private static let sortKey = "jejusai-saved-sort"

    private var section: Section = Section(rawValue: UserDefaults.standard.string(forKey: SavedViewController.tabKey) ?? "") ?? .courses
    private var sortByName = UserDefaults.standard.bool(forKey: SavedViewController.sortKey)
    /// 코스 흐름 필터. `nil`이면 전체.
    private var flowFilter: String?
    /// 장소 카테고리 필터. `nil`이면 전체.
    private var categoryFilter: String?
    /// 펼친 코스의 ID. `nil`이면 처음 카드, 빈 문자열이면 모두 접음.
    private var openCourseID: String?
    private weak var toast: UIView?

    override var pagePalette: PagePalette { .adaptive }

    private var chipOn: UIColor { UIColor(light: UIColor(hex: 0x3049D8), dark: UIColor(hex: 0x4A63EA)) }
    private var chipOff: UIColor { UIColor(light: UIColor(hex: 0xF2EBE3), dark: UIColor(hex: 0x2A3D49)) }
    private var warnFill: UIColor { UIColor(light: UIColor(hex: 0xFFE3DF), dark: UIColor(hex: 0x4A2420)) }
    private var warnInk: UIColor { UIColor(light: UIColor(hex: 0xC0261A), dark: UIColor(hex: 0xFFB4A8)) }
    private var okFill: UIColor { UIColor(light: UIColor(hex: 0xE3F1DE), dark: UIColor(hex: 0x1F3A2C)) }
    private var okInk: UIColor { UIColor(light: UIColor(hex: 0x2F5B29), dark: UIColor(hex: 0x9FE0B4)) }

    private static let flows: [(key: String?, title: String)] = [(nil, "전체"), ("mood", "로컬 무드"), ("weather", "날씨"), ("hallasan", "한라산")]
    private static let categories: [(filter: String?, title: String)] = [
        (nil, "전체"), ("로컬 맛집", "맛집"), ("힐링 · 웰니스", "웰니스"), ("트레킹 · 액티비티", "액티비티"), ("문화 · 공간", "문화"),
    ]

    override func viewWillAppear(_ animated: Bool) {
        // 저장 화면에 들어올 때마다 필터는 "전체"에서 시작한다.
        flowFilter = nil
        categoryFilter = nil
        openCourseID = nil
        super.viewWillAppear(animated)
    }

    override func buildContent() -> [UIView] {
        let courses = SavedCourses.all
        let favorites = FavoritePlaces.entries
        var views: [UIView] = [header(), tabBar(courseCount: courses.count, placeCount: favorites.count)]
        switch section {
        case .courses: views.append(contentsOf: courseViews(courses))
        case .places: views.append(contentsOf: placeViews(favorites))
        }
        return views
    }

    // MARK: 머리

    private func header() -> UIView {
        let title = heading("저장", size: 34)
        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: "arrow.up.arrow.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .bold))
        config.baseForegroundColor = pagePalette.ink
        let sort = UIButton(configuration: config)
        sort.accessibilityLabel = sortByName ? "정렬: 이름순" : "정렬: 최근 저장순"
        sort.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.sortByName.toggle()
            UserDefaults.standard.set(self.sortByName, forKey: Self.sortKey)
            self.reload()
        }, for: .touchUpInside)
        sort.setContentHuggingPriority(.required, for: .horizontal)
        let row = JejuUI.stack(.horizontal, spacing: 8, [title, sort])
        row.alignment = .center
        return row
    }

    private func tabBar(courseCount: Int, placeCount: Int) -> UIView {
        func button(_ title: String, _ target: Section) -> UIButton {
            var config = UIButton.Configuration.filled()
            config.cornerStyle = .medium
            let on = section == target
            config.baseBackgroundColor = on ? pagePalette.card : .clear
            config.baseForegroundColor = on ? pagePalette.ink : pagePalette.muted
            config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 8, bottom: 10, trailing: 8)
            var text = AttributedString(title)
            text.font = .systemFont(ofSize: 15, weight: .heavy)
            config.attributedTitle = text
            let b = UIButton(configuration: config)
            b.accessibilityTraits = on ? [.button, .selected] : .button
            b.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                self.section = target
                UserDefaults.standard.set(target.rawValue, forKey: Self.tabKey)
                // 탭을 누를 때마다 그 탭의 필터는 "전체"에서 시작한다.
                if target == .courses { self.flowFilter = nil } else { self.categoryFilter = nil }
                self.reload()
            }, for: .touchUpInside)
            return b
        }
        let stack = JejuUI.stack(.horizontal, spacing: 4, [button("코스 \(courseCount)", .courses), button("장소 \(placeCount)", .places)]).distributed()
        let container = UIView()
        container.backgroundColor = chipOff
        container.layer.cornerRadius = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 4), stack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -4),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 4), stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -4),
        ])
        return container
    }

    /// 칩 한 줄(가로로 넘치면 옆으로 스크롤).
    private func filterChips(_ titles: [String], selected: Int, onSelect: @escaping (Int) -> Void) -> UIView {
        let chips = titles.enumerated().map { index, title -> UIButton in
            var config = UIButton.Configuration.filled()
            config.cornerStyle = .capsule
            config.baseBackgroundColor = index == selected ? chipOn : chipOff
            config.baseForegroundColor = index == selected ? .white : pagePalette.ink
            config.background.strokeColor = index == selected ? chipOn : pagePalette.line
            config.background.strokeWidth = 1
            config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 13, bottom: 8, trailing: 13)
            var text = AttributedString(title)
            text.font = .systemFont(ofSize: 13, weight: .heavy)
            config.attributedTitle = text
            let b = UIButton(configuration: config)
            b.accessibilityTraits = index == selected ? [.button, .selected] : .button
            b.addAction(UIAction { _ in onSelect(index) }, for: .touchUpInside)
            return b
        }
        let row = JejuUI.stack(.horizontal, spacing: 6, chips)
        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        row.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor), row.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            row.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor), row.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            row.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor), scroll.heightAnchor.constraint(equalToConstant: 38),
        ])
        return scroll
    }

    // MARK: 코스 탭

    private func courseViews(_ all: [SavedCourse]) -> [UIView] {
        let selectedIndex = Self.flows.firstIndex { $0.key == flowFilter } ?? 0
        let chips = filterChips(Self.flows.map(\.title), selected: selectedIndex) { [weak self] index in
            self?.flowFilter = Self.flows[index].key
            self?.openCourseID = nil
            self?.reload()
        }
        var visible = all.filter { flowFilter == nil || $0.mode == flowFilter || (flowFilter == "mood" && $0.mode != "weather" && $0.mode != "hallasan") }
        visible = sortByName
            ? visible.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
            : visible.sorted { ($0.savedAt ?? .distantPast) > ($1.savedAt ?? .distantPast) }
        if visible.isEmpty {
            let empty = all.isEmpty
                ? emptyState(art: "ArtCoast", title: "아직 저장한 코스가 없어요", message: "마음에 드는 코스를 만들어 저장해 보세요.", button: "코스 만들기", tabIndex: 0)
                : emptyState(art: "ArtCoast", title: "이 흐름에는 아직 저장한 코스가 없어요", message: "다른 흐름을 보거나 새 코스를 만들어 저장해 보세요.", button: "코스 만들기", tabIndex: 0)
            return [chips, empty]
        }
        let openID = openCourseID ?? (visible.first?.id ?? visible.first?.key)
        return [chips] + visible.map { courseCard($0, expanded: openID != "" && (($0.id ?? $0.key) == openID)) }
    }

    private func courseThumb(_ course: SavedCourse) -> UIImage? {
        if let halla = course.halla, let found = DemoHallaData().courses.first(where: { $0.id == halla.courseID }) { return UIImage(named: found.art) }
        let first = course.ids.first.flatMap { JejuSample.places[$0] }
        return first.flatMap { UIImage(named: $0.art) }
    }

    private func badge(_ text: String, fill: UIColor, ink: UIColor) -> UIView {
        PaddedLabel(text: text, size: 11, weight: .heavy, color: ink, background: fill)
    }

    private func courseCard(_ course: SavedCourse, expanded: Bool) -> UIView {
        let thumb = UIImageView(image: courseThumb(course))
        thumb.contentMode = .scaleAspectFill
        thumb.clipsToBounds = true
        thumb.layer.cornerRadius = 12
        thumb.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([thumb.widthAnchor.constraint(equalToConstant: 64), thumb.heightAnchor.constraint(equalToConstant: 64)])

        let flowBadge: UIView = {
            switch course.mode {
            case "hallasan": return badge("한라산", fill: UIColor(light: UIColor(hex: 0xFFEBDD), dark: UIColor(hex: 0x4A3020)), ink: UIColor(light: UIColor(hex: 0x8F3C14), dark: UIColor(hex: 0xFFC9A0)))
            case "weather": return badge("날씨", fill: okFill, ink: okInk)
            default: return badge("로컬 무드", fill: UIColor(light: UIColor(hex: 0xE8EBFF), dark: UIColor(hex: 0x26325F)), ink: UIColor(light: UIColor(hex: 0x3049D8), dark: UIColor(hex: 0xC7D4FF)))
            }
        }()
        let name = JejuUI.label(course.displayName, size: 16, weight: .heavy, color: pagePalette.ink, lines: 2)
        let meta = bodyText(course.factsLine, size: 12)
        var dateText = ""
        if let savedAt = course.savedAt {
            let f = DateFormatter(); f.locale = Locale(identifier: "ko_KR"); f.dateFormat = "M.d"
            dateText = "\(f.string(from: savedAt)) 저장"
        }
        let when = bodyText(dateText, size: 11)
        let badgeRow = JejuUI.stack(.horizontal, spacing: 6, [flowBadge, UIView()])
        let text = JejuUI.stack(.vertical, spacing: 3, [name, badgeRow, meta, when])

        let head = JejuUI.stack(.horizontal, spacing: 10, [thumb, text])
        head.alignment = .center
        let toggle = UIControl()
        toggle.translatesAutoresizingMaskIntoConstraints = false
        head.isUserInteractionEnabled = false
        toggle.addSubview(head)
        NSLayoutConstraint.activate([
            head.topAnchor.constraint(equalTo: toggle.topAnchor), head.bottomAnchor.constraint(equalTo: toggle.bottomAnchor),
            head.leadingAnchor.constraint(equalTo: toggle.leadingAnchor), head.trailingAnchor.constraint(equalTo: toggle.trailingAnchor),
        ])
        toggle.isAccessibilityElement = true
        toggle.accessibilityLabel = "\(course.displayName) 상세 \(expanded ? "접기" : "펼치기")"
        toggle.accessibilityTraits = .button
        toggle.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            let id = course.id ?? course.key
            self.openCourseID = expanded ? "" : id
            self.reload()
        }, for: .touchUpInside)

        let more = UIButton(configuration: {
            var c = UIButton.Configuration.plain()
            c.image = UIImage(systemName: "ellipsis", withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .heavy))
            c.baseForegroundColor = pagePalette.muted
            return c
        }())
        more.accessibilityLabel = "편집"
        more.showsMenuAsPrimaryAction = true
        more.menu = UIMenu(children: [
            UIAction(title: "이름 바꾸기", image: UIImage(systemName: "pencil")) { [weak self] _ in self?.rename(course) },
            UIAction(title: "복제해서 편집", image: UIImage(systemName: "plus.square.on.square")) { [weak self] _ in self?.duplicate(course) },
            UIAction(title: "삭제", image: UIImage(systemName: "trash"), attributes: .destructive) { [weak self] _ in self?.delete(course) },
        ])
        more.setContentHuggingPriority(.required, for: .horizontal)
        more.widthAnchor.constraint(equalToConstant: 40).isActive = true

        let top = JejuUI.stack(.horizontal, spacing: 4, [toggle, more])
        top.alignment = .center
        var rows: [UIView] = [top]
        if expanded {
            rows.append(statusView(course))
            let go = largeButton("이 코스로 출발", filled: true, symbol: nil) { [weak self] in self?.open(course) }
            let openButton = largeButton("열기", filled: false, symbol: nil) { [weak self] in self?.open(course) }
            rows.append(JejuUI.stack(.horizontal, spacing: 8, [go, openButton]).distributed())
        }
        return cardContainer(JejuUI.stack(.vertical, spacing: 10, rows), padding: 12, radius: 18)
    }

    /// 지금 시각 기준 상태. 한라산은 입산 마감, 날씨 코스는 지금 날씨에 맞는 플랜을 알려 준다.
    private func statusView(_ course: SavedCourse) -> UIView {
        func box(_ text: String, fill: UIColor, ink: UIColor) -> UIView {
            let label = JejuUI.label(text, size: 12, weight: .heavy, color: ink, lines: 0)
            let box = cardContainer(label, padding: 9, radius: 10)
            box.backgroundColor = fill
            box.layer.borderWidth = 0
            return box
        }
        if course.halla != nil {
            return box("한라산은 출발 전에 입산 마감 시각을 꼭 확인해 주세요. (코스 화면에서 지금 시각 기준으로 다시 계산해요)", fill: warnFill, ink: warnInk)
        }
        let missing = course.ids.contains { JejuSample.places[$0] == nil }
        if missing { return box("⚠ 일부 장소를 찾을 수 없어요", fill: warnFill, ink: warnInk) }
        return box("✓ 열면 지금 시각 기준으로 운영 상태를 다시 확인해요", fill: okFill, ink: okInk)
    }

    // MARK: 코스 동작

    private func open(_ course: SavedCourse) {
        SavedCourses.pendingOpen = course
        tabBarController?.selectedIndex = 2
    }

    private func rename(_ course: SavedCourse) {
        let alert = UIAlertController(title: "코스 이름 바꾸기", message: nil, preferredStyle: .alert)
        alert.addTextField { $0.text = course.displayName; $0.clearButtonMode = .whileEditing }
        alert.addAction(UIAlertAction(title: "취소", style: .cancel))
        alert.addAction(UIAlertAction(title: "저장", style: .default) { [weak self, weak alert] _ in
            let value = alert?.textFields?.first?.text?.trimmingCharacters(in: .whitespaces) ?? ""
            var list = SavedCourses.all
            if let index = list.firstIndex(where: { $0.key == course.key }) {
                list[index].customName = value.isEmpty ? nil : String(value.prefix(30))
                SavedCourses.all = list
            }
            self?.reload()
        })
        present(alert, animated: true)
    }

    private func duplicate(_ course: SavedCourse) {
        var copy = course
        copy.id = UUID().uuidString
        copy.savedAt = Date()
        copy.customName = "\(course.displayName) 복사본"
        copy = SavedCourse(key: "\(course.key):copy:\(Int(Date().timeIntervalSince1970))", title: copy.title, mode: copy.mode, transport: copy.transport,
                           ids: copy.ids, halla: copy.halla, id: copy.id, savedAt: copy.savedAt, customName: copy.customName)
        SavedCourses.all = SavedCourses.all + [copy]
        open(copy)
    }

    private func delete(_ course: SavedCourse) {
        var list = SavedCourses.all
        guard let index = list.firstIndex(where: { $0.key == course.key }) else { return }
        list.remove(at: index)
        SavedCourses.all = list
        reload()
        showUndo("‘\(course.displayName)’ 코스를 삭제했어요.") { [weak self] in
            var restored = SavedCourses.all
            restored.insert(course, at: min(index, restored.count))
            SavedCourses.all = restored
            self?.reload()
        }
    }

    // MARK: 장소 탭

    private func placeViews(_ all: [PlaceEntry]) -> [UIView] {
        let selectedIndex = Self.categories.firstIndex { $0.filter == categoryFilter } ?? 0
        let chips = filterChips(Self.categories.map(\.title), selected: selectedIndex) { [weak self] index in
            self?.categoryFilter = Self.categories[index].filter
            self?.reload()
        }
        let visible = all.filter { categoryFilter == nil || $0.filter == categoryFilter }
        if visible.isEmpty {
            return [chips, emptyState(art: "ArtFood", title: "아직 저장한 장소가 없어요", message: "발견에서 ♡를 눌러 장소를 모아 보세요.", button: "발견 보기", tabIndex: 1)]
        }
        return [chips] + visible.map(placeCard)
    }

    private func placeCard(_ entry: PlaceEntry) -> UIView {
        let image = UIImageView(image: entry.image)
        image.contentMode = .scaleAspectFill
        image.clipsToBounds = true
        image.layer.cornerRadius = 12
        image.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([image.widthAnchor.constraint(equalToConstant: 64), image.heightAnchor.constraint(equalToConstant: 64)])
        let title = JejuUI.label(entry.title, size: 16, weight: .heavy, color: pagePalette.ink, lines: 2)
        let detail = bodyText("\(entry.filter) · \(entry.isIndoor ? "실내" : "야외") · 체류 \(entry.stayMinutes)분", size: 12)
        let heart = UIButton(configuration: {
            var c = UIButton.Configuration.plain()
            c.image = UIImage(systemName: "heart.fill", withConfiguration: UIImage.SymbolConfiguration(weight: .bold))
            c.baseForegroundColor = UIColor(hex: 0xED7640)
            return c
        }())
        heart.accessibilityLabel = "\(entry.title) 좋아요 해제"
        heart.setContentHuggingPriority(.required, for: .horizontal)
        heart.addAction(UIAction { [weak self] _ in
            FavoritePlaces.toggle(entry.id)
            self?.reload()
            self?.showUndo("좋아요를 해제했어요.") { FavoritePlaces.toggle(entry.id); self?.reload() }
        }, for: .touchUpInside)
        let head = JejuUI.stack(.horizontal, spacing: 10, [image, JejuUI.stack(.vertical, spacing: 3, [title, detail]), heart])
        head.alignment = .center
        let add = largeButton(Itinerary.contains(entry.id) ? "코스에 담음 ✓" : "코스에 추가", filled: true, symbol: nil) { [weak self] in
            Itinerary.toggle(entry.id)
            self?.reload()
        }
        let route = largeButton("길찾기", filled: false, symbol: nil) {
            let query = entry.title.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? entry.title
            if let url = URL(string: "https://map.kakao.com/link/search/\(query)") { UIApplication.shared.open(url) }
        }
        return cardContainer(JejuUI.stack(.vertical, spacing: 10, [head, JejuUI.stack(.horizontal, spacing: 8, [add, route]).distributed()]), padding: 12, radius: 18)
    }

    // MARK: 빈 상태 · 토스트

    private func emptyState(art: String, title: String, message: String, button: String, tabIndex: Int) -> UIView {
        let image = UIImageView(image: UIImage(named: art))
        image.contentMode = .scaleAspectFill
        image.clipsToBounds = true
        image.layer.cornerRadius = 56
        image.layer.borderWidth = 3
        image.layer.borderColor = pagePalette.line.resolvedColor(with: traitCollection).cgColor
        image.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([image.widthAnchor.constraint(equalToConstant: 112), image.heightAnchor.constraint(equalToConstant: 112)])
        image.isAccessibilityElement = false
        let titleLabel = JejuUI.label(title, size: 18, weight: .heavy, color: pagePalette.ink, lines: 0)
        titleLabel.textAlignment = .center
        let messageLabel = bodyText(message, size: 14)
        messageLabel.textAlignment = .center
        let cta = largeButton(button, filled: true, symbol: nil) { [weak self] in self?.tabBarController?.selectedIndex = tabIndex }
        let column = JejuUI.stack(.vertical, spacing: 10, [image, titleLabel, messageLabel, cta])
        column.alignment = .center
        column.isLayoutMarginsRelativeArrangement = true
        column.layoutMargins = UIEdgeInsets(top: 36, left: 0, bottom: 12, right: 0)
        return column
    }

    private func showUndo(_ message: String, undo: @escaping () -> Void) {
        toast?.removeFromSuperview()
        let label = JejuUI.label(message, size: 13, weight: .heavy, color: .white, lines: 2)
        var config = UIButton.Configuration.plain()
        var text = AttributedString("되돌리기")
        text.font = .systemFont(ofSize: 13, weight: .heavy)
        text.underlineStyle = .single
        config.attributedTitle = text
        config.baseForegroundColor = UIColor(hex: 0xFFB88A)
        let action = UIButton(configuration: config)
        action.setContentHuggingPriority(.required, for: .horizontal)
        let row = JejuUI.stack(.horizontal, spacing: 8, [label, action])
        row.alignment = .center
        row.isLayoutMarginsRelativeArrangement = true
        row.layoutMargins = UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 8)
        row.backgroundColor = UIColor(hex: 0x231F2B)
        row.layer.cornerRadius = 14
        row.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20), row.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            row.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
        ])
        toast = row
        action.addAction(UIAction { [weak row] _ in row?.removeFromSuperview(); undo() }, for: .touchUpInside)
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak row] in row?.removeFromSuperview() }
    }
}
