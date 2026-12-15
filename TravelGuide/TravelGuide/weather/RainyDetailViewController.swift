import CoreLocation
import UIKit

final class RainyDetailViewController: PageViewController {
    var place: Place?

    override var pagePalette: PagePalette { .adaptive }
    override var hidesJourneyBar: Bool { true }

    @IBOutlet private weak var photo: UIImageView!
    @IBOutlet private weak var photoCaption: UILabel!
    @IBOutlet private weak var placeName: UILabel!
    @IBOutlet private weak var locationLabel: UILabel!
    @IBOutlet private weak var recommendation: UIStackView!
    @IBOutlet private weak var visitDetails: UIStackView!
    @IBOutlet private weak var mapLinks: UIStackView!
    @IBOutlet private weak var feedback: UIStackView!
    @IBOutlet private weak var courseAction: UIStackView!

    override func viewDidLoad() {
        super.viewDidLoad()
        guard let place else { return }
        PlacePhoto.show(place, in: photo) { [weak self] in
            self?.photoCaption.isHidden = true
        }
    }

    override func reload() {
        guard let place else {
            content.isHidden = true
            return
        }
        placeName.text = place.name
        placeName.textColor = pagePalette.ink
        photoCaption.textColor = pagePalette.muted
        locationLabel.text = locationText(for: place)
        locationLabel.textColor = pagePalette.muted

        var reason: [UIView] = [heading("왜 오늘 가면 좋을까?", size: 16), bodyText(recommendationText(for: place), size: 14)]
        if place.name == "엉또폭포" {
            reason.append(bodyText("권역 예보만으로 폭포 물줄기를 확인할 수 없어요.", size: 13))
            let cctv = URL(string: "https://www.funjeju.com/bbs/board.php?bo_table=cctv&wr_id=53")
            reason.append(linkButton("엉또폭포 CCTV 보기", url: cctv))
        }
        replaceContent(in: recommendation, with: [cardContainer(JejuUI.stack(.vertical, spacing: 8, reason))])
        replaceContent(in: visitDetails, with: [visitCard(for: place)])

        let query = place.name.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        let kakao = URL(string: "https://map.kakao.com/link/to/\(query),\(place.latitude),\(place.longitude)")
        let naver = URL(string: "https://map.naver.com/p/search/\(query)")
        replaceContent(in: mapLinks, with: [linkButton("카카오맵 길찾기", url: kakao, filled: true), linkButton("네이버지도 열기", url: naver)])

        let key = "weather.placeFeedback.\(place.id)"
        let selected = UserDefaults.standard.string(forKey: key)
        let choices = ["좋았어요", place.name == "엉또폭포" ? "물이 없었어요" : "별로였어요"]
        let buttons = choices.map { choice in
            let button = largeButton(choice, filled: choice == selected, symbol: nil) { [weak self] in
                UserDefaults.standard.set(choice, forKey: key)
                self?.reload()
            }
            if choice == selected { button.accessibilityTraits.insert(.selected) }
            return button
        }
        let prompt = selected == nil ? "다녀온 뒤 한 번 눌러 주세요." : "이 기기에 평가를 기록했어요."
        let feedbackContent = JejuUI.stack(.vertical, spacing: 8, [
            heading("다녀와 보니 어땠어요?", size: 16), bodyText(prompt, size: 13),
            JejuUI.stack(.horizontal, spacing: 8, buttons).distributed(),
        ])
        replaceContent(in: feedback, with: [cardContainer(feedbackContent)])

        let added = Itinerary.contains(place.id)
        let course = largeButton(added ? "✓ 코스에 담음" : "+ 코스에 담기", filled: true, symbol: nil) { [weak self] in
            Itinerary.toggle(place.id)
            if !added, Itinerary.contains(place.id) {
                self?.go("WEA-VC-004-button-1-segue")
            } else {
                self?.reload()
            }
        }
        replaceContent(in: courseAction, with: [course])
    }

    private func locationText(for place: Place) -> String {
        let start = TripStartStore.current?.coordinate ?? (TripStartStore.lastRegion ?? .all).center
        let origin = CLLocation(latitude: start.latitude, longitude: start.longitude)
        let destination = CLLocation(latitude: place.latitude, longitude: place.longitude)
        let kilometers = origin.distance(from: destination) / 1_000
        return "\(place.locality) · 직선거리 약 \(kilometers.formatted(.number.precision(.fractionLength(1))))km"
    }

    private func recommendationText(for place: Place) -> String {
        switch place.name.replacingOccurrences(of: " ", with: "") {
        case "엉또폭포": return "산지에 큰비가 온 뒤, 평소 마른 절벽에서 물줄기를 볼 수도 있어요."
        case "사려니숲길", "한라산둘레길7구간사려니숲길": return "가벼운 비가 내리면 삼나무 숲의 향과 소리가 더 선명해져요."
        case "비자림": return "빗방울이 남은 비자나무 사이로 천천히 산책하기 좋아요."
        case "절물자연휴양림", "제주절물자연휴양림": return "삼나무 사이 데크길에서 잔잔한 빗소리를 들을 수 있어요."
        case "제주도립김창열미술관": return "빗소리를 뒤로하고 물방울을 그린 회화에 집중할 수 있어요."
        case "국립제주박물관": return "비를 피하면서 제주와 탐라의 이야기를 둘러볼 수 있어요."
        case "빛의벙커": return "제주 옛 통신 벙커 안에서 빛과 음악을 감상할 수 있어요."
        case "기당미술관": return "비 오는 날, 변시지 화백이 그린 제주 풍경을 감상할 수 있어요."
        case "애월더선셋": return "큰 창 너머로 비 내리는 애월 바다를 보며 쉬어 갈 수 있어요."
        case "이춘옥원조고등어쌈밥제주애월본점": return "고등어와 묵은지로 제주식 한 끼를 즐길 수 있어요."
        case "인터뷰책방": return "비 오는 오후, 제주를 다룬 책과 독립출판물을 살펴볼 수 있어요."
        default:
            if place.isIndoor == true { return "비를 피해 쉬어 갈 수 있는 \(place.locality)의 실내 장소예요." }
            return "비 오는 날 둘러볼 곳으로 분류된 \(place.locality)의 \(place.categoryName)예요."
        }
    }

    private func visitCard(for place: Place) -> UIView {
        let weekdays = ["mon": "월", "tue": "화", "wed": "수", "thu": "목", "fri": "금", "sat": "토", "sun": "일"]
        var hours = place.openingHours.intervals.map { interval in
            let days = Set(interval.weekdays) == Set(weekdays.keys) ? "매일"
                : interval.weekdays.compactMap { weekdays[$0] }.joined(separator: "·")
            return "\(days) \(interval.opensAt)–\(interval.closesAt)"
        }
        if place.openingHours.status == "alwaysOpen" { hours = ["상시 개방"] }
        if hours.isEmpty { hours = ["공식 안내 확인"] }
        if let note = place.openingHours.note, !note.isEmpty { hours.append(note) }
        let shortestWalk = place.usageTime?.minimumMinutes ?? place.usageTime?.ascentMinutes
        let longestWalk = place.usageTime?.maximumMinutes
        let walking = [shortestWalk, longestWalk == shortestWalk ? nil : longestWalk].compactMap { $0 }
        let walkingTime = walking.isEmpty ? "공식 안내 확인" : walking.map(String.init).joined(separator: "~") + "분"
        let parking = place.parkingCapacity.map { "\($0)면" } ?? "공식 안내 확인"
        let values = [
            ("주소", place.address), ("카테고리", place.categoryName),
            ("운영시간", hours.joined(separator: "\n")),
            ("걷기", walkingTime), ("요금", "공식 안내 확인"), ("주차", parking),
            ("준비물", place.isIndoor == false ? "우비·미끄럼 방지 신발" : "공식 안내 확인"),
        ]
        var rows: [UIView] = values.map { title, value in
            let label = bodyText(title, size: 13)
            label.widthAnchor.constraint(equalToConstant: 68).isActive = true
            let row = JejuUI.stack(.horizontal, spacing: 10, [label, bodyText(value, size: 14)])
            row.alignment = .top
            return row
        }
        if let url = URL(string: place.detailsSourceURL ?? place.sourceURL), url.scheme == "https" || url.scheme == "http" {
            rows.append(linkButton("공식 장소 정보", url: url))
        }
        return cardContainer(JejuUI.stack(.vertical, spacing: 9, rows))
    }

    private func linkButton(_ title: String, url: URL?, filled: Bool = false) -> UIButton {
        let button = largeButton(title, filled: filled, symbol: nil) {
            if let url { UIApplication.shared.open(url) }
        }
        button.configuration?.titleLineBreakMode = .byWordWrapping
        button.isEnabled = url != nil
        return button
    }

    private func replaceContent(in stack: UIStackView, with views: [UIView]) {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        views.forEach { stack.addArrangedSubview($0) }
    }
}
