import CoreLocation
import CoreGraphics

/// 홈 지도에서 고르는 여행 권역 6개. (담당: B · 메인 지도·위치)
///
/// - `code`는 화면 사이에서 권역을 주고받을 때 쓰는 문자열이다.
///   `Place.region`의 권역 코드(F 담당)가 확정되기 전까지 쓰는 **임시 코드**다.
///   `Place.region`의 예시 값 `seogwipoCity`는 행정구역(시) 단위라 이 권역과 1:1로 맞지 않는다.
///   자세한 내용은 docs/spec/home-map-handoff.md 참고.
/// - 중심 좌표는 대략값이다.
enum TravelRegion: String, CaseIterable, Codable {
    case all
    case west
    case north
    case east
    case south
    case hallasan

    /// 화면 사이에서 주고받는 권역 코드(임시). `TravelRegion(rawValue:)`로 되돌린다.
    var code: String { rawValue }

    /// 하단 권역 버튼에 쓰는 짧은 이름.
    var buttonTitle: String {
        switch self {
        case .all: "제주전역"
        case .west: "서부"
        case .north: "북부"
        case .east: "동부"
        case .south: "남부"
        case .hallasan: "한라산"
        }
    }

    /// 지도와 안내 문구에 쓰는 지명.
    var placeName: String {
        switch self {
        case .all: "제주 전역"
        case .west: "애월/한림"
        case .north: "제주시/공항"
        case .east: "성산/구좌"
        case .south: "서귀포/중문"
        case .hallasan: "한라산"
        }
    }

    /// 권역 중심 좌표(대략값). 직접 고른 경우 이 좌표가 출발 좌표가 된다.
    var center: CLLocationCoordinate2D {
        switch self {
        case .all: CLLocationCoordinate2D(latitude: 33.38, longitude: 126.55)
        case .west: CLLocationCoordinate2D(latitude: 33.46, longitude: 126.33)
        case .north: CLLocationCoordinate2D(latitude: 33.50, longitude: 126.53)
        case .east: CLLocationCoordinate2D(latitude: 33.46, longitude: 126.92)
        case .south: CLLocationCoordinate2D(latitude: 33.25, longitude: 126.56)
        case .hallasan: CLLocationCoordinate2D(latitude: 33.36, longitude: 126.53)
        }
    }

    /// 섬 일러스트(JejuIslandMap, 3:2) 위에서 지명을 놓을 위치. 이미지 너비·높이에 대한 비율(0...1).
    /// 서·북·동·남은 시안(jeju-region-map.html)의 핀 위치, 한라산은 일러스트의 산 위치에 맞췄다.
    /// 제주 전역은 지명을 따로 두지 않는다.
    var mapAnchor: CGPoint? {
        switch self {
        case .all: nil
        case .west: CGPoint(x: 0.24, y: 0.60)
        case .north: CGPoint(x: 0.48, y: 0.34)
        case .east: CGPoint(x: 0.77, y: 0.42)
        case .south: CGPoint(x: 0.52, y: 0.69)
        case .hallasan: CGPoint(x: 0.50, y: 0.47)
        }
    }

    /// "제주 전역"을 뺀 실제 권역 5개. GPS로 가장 가까운 권역을 찾을 때 쓴다.
    static let areas: [TravelRegion] = allCases.filter { $0 != .all }

    /// 제주도 대략 범위. 이 밖이면 "제주 밖"으로 본다.
    static func isInJeju(_ coordinate: CLLocationCoordinate2D) -> Bool {
        (33.10...33.60).contains(coordinate.latitude) && (126.10...127.00).contains(coordinate.longitude)
    }

    /// 좌표에서 중심이 가장 가까운 권역. 제주 밖이면 nil.
    static func nearest(to coordinate: CLLocationCoordinate2D) -> TravelRegion? {
        guard isInJeju(coordinate) else { return nil }
        let here = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        return areas.min { lhs, rhs in
            here.distance(from: CLLocation(latitude: lhs.center.latitude, longitude: lhs.center.longitude))
                < here.distance(from: CLLocation(latitude: rhs.center.latitude, longitude: rhs.center.longitude))
        }
    }
}
