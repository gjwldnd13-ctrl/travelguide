import UIKit

/// 저장한 코스와 좋아요한 장소를 모아 보여 주는 화면.
final class SavedViewController: PageViewController {
    private enum Segue {
        static let themes = "SAV-VC-001-button-1-segue"
        static let home = "SAV-VC-001-button-2-segue"
    }

    override var pagePalette: PagePalette { .sky }

    override func buildContent() -> [UIView] {
        var views: [UIView] = [heading("저장한 코스")]

        let courses = SavedCourses.all
        if courses.isEmpty {
            views.append(bodyText("저장한 코스가 없어요.", size: 17))
        } else {
            views.append(contentsOf: courses.map(courseCard))
        }

        let favorites = FavoritePlaces.entries
        views.append(countHeading("좋아요한 장소", count: favorites.count))
        if favorites.isEmpty {
            views.append(bodyText("좋아요한 장소가 없어요. 발견에서 ♡를 눌러 보세요.", size: 16))
        } else {
            views.append(contentsOf: favorites.map(placeRow))
        }

        let actions = JejuUI.stack(.horizontal, spacing: 10, [
            largeButton("다른 테마 보기", filled: true) { [weak self] in self?.go(Segue.themes) },
            largeButton("메인 지도", filled: false) { [weak self] in self?.go(Segue.home) },
        ]).distributed()
        views.append(actions)
        return views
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

    private func placeRow(_ entry: PlaceEntry) -> UIView {
        let image = UIImageView(image: entry.image)
        image.contentMode = .scaleAspectFill
        image.clipsToBounds = true
        image.layer.cornerRadius = 10
        image.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([image.widthAnchor.constraint(equalToConstant: 64), image.heightAnchor.constraint(equalToConstant: 52)])
        let title = JejuUI.label(entry.title, size: 16, weight: .heavy, color: pagePalette.ink)
        let detail = bodyText("\(entry.isIndoor ? "실내" : "야외") · 체류 예시 \(entry.stayMinutes)분", size: 13)
        let row = JejuUI.stack(.horizontal, spacing: 12, [image, JejuUI.stack(.vertical, spacing: 2, [title, detail])])
        row.alignment = .center
        return cardContainer(row, padding: 10, radius: 16)
    }
}
