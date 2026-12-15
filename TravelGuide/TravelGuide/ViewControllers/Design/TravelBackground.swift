import UIKit

/// 시트 뒤의 분위기용 사진. 장소 카드의 실사진과 분리한다.
enum TravelBackground {
    private static let root = "https://storage.googleapis.com/jeju-sai-dev-8a076-public-catalog/backgroundImages/"
    private static let bundled: [String: [URL]] = {
        guard let url = Bundle.main.url(forResource: "backgroundImages", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let manifest = try? JSONDecoder().decode([String: [URL]].self, from: data) else { return [:] }
        return manifest
    }()

    private static var remote: [String: [URL]]?

    static func catalog() async -> [String: [URL]] {
        if let remote { return remote }
        guard let url = URL(string: root + "v2/backgroundImages.json"),
              let data = await fetch(url, type: "application/json"),
              let result = try? JSONDecoder().decode([String: [URL]].self, from: data),
              bundled.keys.allSatisfy({ result[$0]?.isEmpty == false }),
              result.values.joined().allSatisfy({ $0.absoluteString.hasPrefix(root) && $0.pathExtension == "jpg" })
        else { return bundled }
        remote = result
        return result
    }

    private static func fetch(_ url: URL, type: String) async -> Data? {
        let request = URLRequest(url: url, timeoutInterval: 8)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200, response.mimeType == type else { return nil }
        return data
    }

    static func group(for place: Place) -> String {
        switch place.filter {
        case "맛집·카페": return "food"
        case "자연·관광": return "nature"
        case "문화·시장": return "culture"
        case "산책·액티비티": return "activity"
        case "숙박": return "lodging"
        case "교통·주차": return "transport"
        case "한라산": return "hallasan"
        default: return "facility"
        }
    }

    static func timeGroup(at date: Date = Date()) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        switch calendar.component(.hour, from: date) {
        case 5..<10: return "morning"
        case 10..<17: return "day"
        case 17..<20: return "sunset"
        default: return "night"
        }
    }

    static func show(_ group: String, in view: UIImageView, place: Place? = nil, fallbackImage: UIImage? = nil,
                     onActual: (() -> Void)? = nil) -> Task<Void, Never> {
        view.contentMode = .scaleAspectFill
        view.clipsToBounds = true
        view.image = fallbackImage ?? place?.image ?? UIImage(named: "ArtCoast")
        view.accessibilityLabel = "제주 분위기 예시 이미지"
        return Task { [weak view] in
            if let place, let url = PlacePhoto.actualURL(place), let actual = await PlacePhoto.load(url) {
                guard !Task.isCancelled else { return }
                view?.image = actual
                view?.accessibilityLabel = place.name
                onActual?()
                return
            }
            let groups = await catalog()
            let time = timeGroup()
            for key in group == time ? [group] : [group, time] {
                for url in (groups[key] ?? []).shuffled() {
                    guard !Task.isCancelled, view != nil else { return }
                    guard let data = await fetch(url, type: "image/jpeg"),
                          let image = UIImage(data: data), !Task.isCancelled else { continue }
                    view?.image = image
                    return
                }
            }
        }
    }
}
