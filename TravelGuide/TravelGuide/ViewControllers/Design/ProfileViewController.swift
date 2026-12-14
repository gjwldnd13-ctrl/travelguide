import UIKit

/// 마이 탭. 내 활동 요약, 여행 취향, 확인 사항, 온보딩 다시 보기를 보여 준다.
final class ProfileViewController: PageViewController {
    private static let onboardingSegue = "PRO-VC-001-button-1-segue"

    override func buildContent() -> [UIView] {
        let courses = JourneyStore.shared.courses
        return [
            heading("마이", size: 34),
            stats(courses: courses.count, places: JourneyStore.shared.ids(.favorite).count, itinerary: JourneyStore.shared.ids(.itinerary).count),
            recentCourse(courses.last),
            preferenceCard(),
            notesCard(),
            dataCard(),
        ]
    }

    private func stats(courses: Int, places: Int, itinerary: Int) -> UIView {
        func tile(_ value: Int, _ title: String) -> UIView {
            let number = JejuUI.label("\(value)", size: 30, weight: .heavy, color: pagePalette.accent)
            number.textAlignment = .center
            let caption = JejuUI.label(title, size: 12, weight: .bold, color: pagePalette.ink)
            caption.textAlignment = .center
            let column = JejuUI.stack(.vertical, spacing: 2, [number, caption])
            let card = cardContainer(column, padding: 14, radius: 18)
            card.isAccessibilityElement = true
            card.accessibilityLabel = "\(title) \(value)"
            return card
        }
        return JejuUI.stack(.horizontal, spacing: 8, [tile(courses, "저장한 코스"), tile(places, "좋아요한 장소"), tile(itinerary, "담은 일정")]).distributed()
    }

    private func recentCourse(_ course: SavedCourse?) -> UIView {
        let title = JejuUI.label("최근 저장한 코스", size: 18, weight: .heavy, color: pagePalette.ink)
        let body: UILabel
        if let course {
            body = bodyText("\(course.title)\n\(PlaceCatalog.shared.resolve(course.ids).map(\.name).joined(separator: " → "))", size: 14)
        } else {
            body = bodyText("아직 저장한 코스가 없어요. 코스 화면에서 ‘코스 저장’을 눌러 보세요.", size: 14)
        }
        return cardContainer(JejuUI.stack(.vertical, spacing: 8, [title, body]))
    }

    private func preferenceCard() -> UIView {
        let selected = TravelPreference.selected
        let names = TravelPreference.allCases.filter(selected.contains).map(\.title)
        let rows = [
            ("여행 취향", names.isEmpty ? "선택 안 함" : names.joined(separator: ", ")), ("여행 권역", "제주 서부"), ("이동수단", "자동차"),
            ("지금 컨디션", "🌿 여유롭게"), ("남은 여행 시간", "4시간"), ("날씨 기준", "제주 현지 위치 기반 · 비 14°C"),
        ].map { name, value -> UIView in
            let key = JejuUI.label(name, size: 13, color: pagePalette.muted, lines: 0)
            key.widthAnchor.constraint(equalToConstant: 84).isActive = true
            let text = JejuUI.label(value, size: 15, weight: .heavy, color: pagePalette.ink, lines: 0)
            let row = JejuUI.stack(.horizontal, spacing: 8, [key, text])
            row.alignment = .firstBaseline
            return row
        }
        return cardContainer(JejuUI.stack(.vertical, spacing: 12, rows))
    }

    private func notesCard() -> UIView {
        let items = [
            ("운영 시간", "운영 시간은 달라질 수 있어요. 방문 전 공식 안내를 확인해 주세요."),
            ("날씨", "날씨와 권역별 비 소식은 예시 값이에요. 실제 출발 전에 예보를 다시 확인해 주세요."),
            ("저장 위치", "취향, 저장한 코스, 좋아요한 장소는 이 기기에만 저장돼요."),
            ("이동 시간", "이동 시간과 도착 예상 시각은 대략값이에요. 교통 상황에 따라 달라질 수 있어요."),
        ].map { name, text -> UIView in
            let label = UILabel()
            label.numberOfLines = 0
            let string = NSMutableAttributedString(string: "\(name)  ", attributes: [
                .font: UIFont.systemFont(ofSize: 14, weight: .heavy), .foregroundColor: pagePalette.ink,
            ])
            string.append(NSAttributedString(string: text, attributes: [
                .font: UIFont.systemFont(ofSize: 14), .foregroundColor: pagePalette.muted,
            ]))
            label.attributedText = string
            return label
        }
        let title = JejuUI.label("꼭 확인해 주세요", size: 18, weight: .heavy, color: pagePalette.ink)
        return cardContainer(JejuUI.stack(.vertical, spacing: 10, [title] + items))
    }

    private func dataCard() -> UIView {
        let title = JejuUI.label("테스트 & 데이터", size: 18, weight: .heavy, color: pagePalette.ink)
        let replay = largeButton("온보딩 다시 보기", filled: false, symbol: nil) { [weak self] in
            self?.go(Self.onboardingSegue)
        }
        let clear = largeButton("저장 데이터 지우기", filled: false, symbol: nil) { [weak self] in
            JourneyStore.shared.clear()
            self?.reload()
        }
        return cardContainer(JejuUI.stack(.vertical, spacing: 10, [title, replay, clear]))
    }
}
