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

    /// 로컬 무드는 제목에 맞는 v2 목록의 파일만 사용한다. 실패하면 같은 테마의 번들 사진을 유지한다.
    static func showMood(_ photos: [String], in view: UIImageView, fallback: String) -> Task<Void, Never> {
        view.contentMode = .scaleAspectFill
        view.clipsToBounds = true
        view.image = UIImage(named: fallback)
        view.accessibilityLabel = "제주 분위기 예시 이미지"
        return Task { [weak view] in
            let groups = await catalog()
            for photo in photos.shuffled() {
                guard !Task.isCancelled, view != nil else { return }
                guard let url = groups.values.joined().first(where: { $0.lastPathComponent == "jeju-bg-\(photo).jpg" }),
                      let data = await fetch(url, type: "image/jpeg"),
                      let image = UIImage(data: data) else { continue }
                guard !Task.isCancelled else { return }
                view?.image = image
                return
            }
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
