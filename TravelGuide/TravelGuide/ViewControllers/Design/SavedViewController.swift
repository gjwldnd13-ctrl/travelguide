import UIKit

/// 저장한 코스와 좋아요한 장소를 모아 보여 주는 화면.
final class SavedViewController: PageViewController {
    private enum Segue {
        static let discover = "SAV-VC-001-discover"
        static let themes = "SAV-VC-001-button-1-segue"
        static let home = "SAV-VC-001-button-2-segue"
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        NotificationCenter.default.addObserver(self, selector: #selector(catalogUpdated),
                                               name: PlaceCatalog.didChange, object: nil)
    }

    @objc private func catalogUpdated() {
        if viewIfLoaded?.window != nil { reload() }
    }

    override var pagePalette: PagePalette { .sky }

    override func buildContent() -> [UIView] {
        var views: [UIView] = [heading("저장한 코스")]

        if let error = JourneyStore.shared.errorMessage { views.append(bodyText(error)) }
        let courses = SavedCourses.all
        if courses.isEmpty {
            views.append(emptyCard("아직 저장한 코스가 없어요", hint: "마음에 드는 코스를 만들어 저장해 보세요.",
                                   action: "코스 만들기", segue: Segue.themes))
        } else {
            views.append(contentsOf: AdaptiveCardRow.rows(courses.map(courseCard)))
        }

        let itinerary = PlaceCatalog.shared.resolve(JourneyStore.shared.ids(.itinerary))
        if !itinerary.isEmpty {
            views.append(countHeading("내 일정", count: itinerary.count))
            views.append(contentsOf: AdaptiveCardRow.rows(itinerary.map { placeRow($0, kind: .itinerary) }))
            views.append(largeButton("담은 순서로 코스 보기", filled: true) { [weak self] in
                let storyboard = UIStoryboard(name: "Course", bundle: nil)
                guard let route = storyboard.instantiateViewController(withIdentifier: "localCourse") as? LocalCourseViewController else { return }
                route.itineraryIDs = itinerary.map(\.id)
                self?.navigationController?.pushViewController(route, animated: true)
            })
        }

        let favorites = PlaceCatalog.shared.resolve(FavoritePlaces.ids)
        views.append(countHeading("좋아요한 장소", count: favorites.count))
        if favorites.isEmpty {
            views.append(emptyCard("좋아요한 장소가 없어요", hint: "발견에서 ♡를 눌러 장소를 모아 보세요.",
                                   action: "발견 보기", segue: Segue.discover))
        } else {
            let included = Set(itinerary.map(\.id))
            let rows = favorites.map { placeRow($0, kind: .favorite, included: included.contains($0.id)) }
            views.append(contentsOf: AdaptiveCardRow.rows(rows))
        }

        var actions: [UIView] = []
        if !courses.isEmpty {
            actions.append(largeButton("다른 테마 보기", filled: true) { [weak self] in self?.go(Segue.themes) })
        }
        actions.append(largeButton("메인 지도", filled: false) { [weak self] in self?.go(Segue.home) })
        views.append(JejuUI.stack(.horizontal, spacing: 10, actions).distributed())
        return views
    }

    private func emptyCard(_ title: String, hint: String, action: String, segue: String) -> UIView {
        let button = largeButton(action, filled: true) { [weak self] in self?.go(segue) }
        return cardContainer(JejuUI.stack(.vertical, spacing: 10, [
            heading(title, size: 18), bodyText(hint), button
        ]))
    }

    private func countHeading(_ title: String, count: Int) -> UIView {
        let text = NSMutableAttributedString(string: "\(title) ", attributes: [
            .font: UIFont.systemFont(ofSize: 22, weight: .heavy), .foregroundColor: pagePalette.ink,
        ])
        text.append(NSAttributedString(string: "\(count)", attributes: [
            .font: UIFont.systemFont(ofSize: 22, weight: .heavy), .foregroundColor: pagePalette.highlight,
        ]))
        let label = UILabel()
        label.attributedText = text
        label.accessibilityLabel = "\(title) \(count)개"
        return label
    }

    private func courseCard(_ course: SavedCourse) -> UIView {
        let title = JejuUI.label(course.title, size: 18, weight: .heavy, color: pagePalette.ink, lines: 0)
        let routeLines = course.routeSummary.components(separatedBy: "\n").map { line -> UILabel in
            let label = bodyText(line, size: 14)
            label.setContentCompressionResistancePriority(.required, for: .vertical)
            return label
        }
        let route = JejuUI.stack(.vertical, spacing: 2, routeLines)
        let facts = bodyText(course.factsLine, size: 13)

        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: "heart.fill", withConfiguration: UIImage.SymbolConfiguration(weight: .bold))
        config.baseForegroundColor = UIColor(hex: 0xD6336C)
        let remove = UIButton(configuration: config)
        remove.accessibilityLabel = "\(course.title) 저장 해제"
        remove.addAction(UIAction { [weak self] _ in
            SavedCourses.toggle(course)
            self?.reload()
        }, for: .touchUpInside)
        remove.setContentHuggingPriority(.required, for: .horizontal)

        // 글이 길어도 카드 너비에 맞춰 줄바꿈되도록 글 묶음을 카드에 바로 붙이고, 하트는 오른쪽 위에 겹쳐 둔다.
        let text = JejuUI.stack(.vertical, spacing: 4, [title, route, facts])
        text.isLayoutMarginsRelativeArrangement = true
        text.layoutMargins = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 40)
        let card = cardContainer(text)
        remove.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(remove)
        NSLayoutConstraint.activate([
            remove.topAnchor.constraint(equalTo: card.topAnchor, constant: 6),
            remove.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -6),
            remove.widthAnchor.constraint(equalToConstant: 44),
            remove.heightAnchor.constraint(equalToConstant: 44),
        ])
        return card
    }

    private func placeRow(_ entry: Place, kind: JourneyStore.Kind, included: Bool = false) -> UIView {
        let image = UIImageView()
        PlacePhoto.show(entry, in: image)
        image.contentMode = .scaleAspectFill
        image.clipsToBounds = true
        image.layer.cornerRadius = 10
        image.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([image.widthAnchor.constraint(equalToConstant: 64), image.heightAnchor.constraint(equalToConstant: 52)])
        let title = JejuUI.label(entry.name, size: 16, weight: .heavy, color: pagePalette.ink, lines: 0)
        let detail = bodyText(entry.address, size: 13)
        let remove = UIButton(type: .system)
        let favorite = kind == .favorite
        remove.setImage(UIImage(systemName: favorite ? "heart.fill" : "minus.circle"), for: .normal)
        remove.tintColor = favorite ? .systemPink : pagePalette.accent
        remove.accessibilityLabel = entry.name + (favorite ? " 좋아요 취소" : " 일정에서 빼기")
        remove.widthAnchor.constraint(equalToConstant: 44).isActive = true
        remove.heightAnchor.constraint(equalToConstant: 44).isActive = true
        remove.addAction(UIAction { [weak self] _ in
            JourneyStore.shared.toggle(kind, id: entry.id)
            self?.reload()
        }, for: .touchUpInside)
        let text = JejuUI.stack(.vertical, spacing: 2, [title, detail])
        if favorite {
            let label = included ? "일정에서 빼기" : "일정에 담기"
            let button = UIButton(type: .system)
            button.setTitle(label, for: .normal)
            button.accessibilityLabel = entry.name + " " + label
            button.contentHorizontalAlignment = .leading
            button.tintColor = pagePalette.accent
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
            button.addAction(UIAction { [weak self] _ in
                JourneyStore.shared.toggle(.itinerary, id: entry.id)
                self?.reload()
            }, for: .touchUpInside)
            text.addArrangedSubview(button)
        }
        let row = JejuUI.stack(.horizontal, spacing: 12, [image, text, remove])
        row.alignment = .center
        return cardContainer(row, padding: 10, radius: 16)
    }
}
