import UIKit

extension Place {
    /// 장소 사진을 불러오기 전이나 사진이 없을 때 표시할 분류별 이미지.
    var art: String {
        switch category {
        case "restaurant", "market": return "ArtFood"
        case "cafe": return "ArtCafe"
        case "museum": return "ArtGallery"
        case "beach", "touristAttraction": return "ArtCoast"
        case "park", "walkingTrail": return "ArtForest"
        default: return "ArtTerrain"
        }
    }

    var image: UIImage? { UIImage(named: art) }
}

/// 공개 사진이 등록된 ID만 요청한다. 미등록 장소와 네트워크 오류에는 분류별 이미지를 사용한다.
enum PlacePhoto {
    // Bernard Gagnon, Wikimedia Commons, CC0 1.0. 원본과 등록 절차는 docs/spec/place-photos.md 참고.
    static let available: Set<String> = [
        "jeju-visit-cont-000000000500349", "jeju-park-88fc8d18b2a4e917", "jeju-tourist-02a77e8b1325cb6b"
    ]
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 24 * 1024 * 1024
        return cache
    }()
    private static var downloads: [String: Task<UIImage?, Never>] = [:]

    static func load(_ id: String) async -> UIImage? {
        guard available.contains(id) else { return nil }
        if let cached = cache.object(forKey: id as NSString) { return cached }
        if let download = downloads[id] { return await download.value }
        let download = Task<UIImage?, Never> {
            let bucket = "jeju-sai-dev-8a076.firebasestorage.app"
            guard let url = URL(string: "https://firebasestorage.googleapis.com/v0/b/\(bucket)/o/placeImages%2F\(id).jpg?alt=media"),
                  let (data, response) = try? await URLSession.shared.data(from: url),
                  (response as? HTTPURLResponse)?.statusCode == 200, response.mimeType == "image/jpeg",
                  let photo = UIImage(data: data) else { return nil }
            return await photo.byPreparingForDisplay() ?? photo
        }
        downloads[id] = download
        defer { downloads[id] = nil }
        guard let photo = await download.value else { return nil }
        cache.setObject(photo, forKey: id as NSString, cost: Int(photo.size.width * photo.size.height * 4))
        return photo
    }

    @discardableResult
    static func show(_ place: Place, in view: UIImageView) -> Task<Void, Never>? {
        view.image = place.image
        guard available.contains(place.id) else { return nil }
        return Task { [weak view] in
            guard let photo = await load(place.id), !Task.isCancelled else { return }
            view?.image = photo
        }
    }
}
