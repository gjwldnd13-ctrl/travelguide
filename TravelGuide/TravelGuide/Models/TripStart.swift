import CoreLocation
import Foundation

/// 홈 지도에서 "여행 코스 만들기"를 눌렀을 때 다음 화면으로 넘기는 출발 정보. (담당: B)
/// 꺼내 쓰는 방법은 docs/spec/home-map-handoff.md 참고.
struct TripStart: Equatable {
    /// 위치를 어떻게 정했는지.
    enum Source: String {
        /// GPS로 현재 위치를 얻어 가장 가까운 권역을 골랐다.
        case gps
        /// 사용자가 권역 버튼으로 직접 골랐다(권한 거부·위치 실패·제주 밖 포함).
        case manual
    }

    let region: TravelRegion
    /// 출발 좌표. GPS면 실제 현재 위치, 직접 골랐으면 권역 중심 좌표.
    let coordinate: CLLocationCoordinate2D
    let source: Source

    static func == (lhs: TripStart, rhs: TripStart) -> Bool {
        lhs.region == rhs.region && lhs.source == rhs.source
            && lhs.coordinate.latitude == rhs.coordinate.latitude
            && lhs.coordinate.longitude == rhs.coordinate.longitude
    }
}

/// 출발 정보를 받을 화면이 채택하는 프로토콜.
/// 홈은 다음 화면을 띄우기 직전에 이 프로토콜을 채택한 화면이면 `tripStart`를 넣어 준다.
protocol TripStartReceiving: AnyObject {
    var tripStart: TripStart? { get set }
}

/// 마지막으로 넘긴 출발 정보를 앱 안에서 꺼내 볼 수 있는 곳.
/// 홈 다음의 어느 화면(C·D·E)에서도 `TripStartStore.current`로 읽을 수 있다.
enum TripStartStore {
    /// 출발 정보가 바뀔 때 보내는 알림. `object`는 새 `TripStart`.
    static let didChangeNotification = Notification.Name("TripStartStore.didChange")

    private static let lastRegionKey = "home.lastRegionCode"

    /// 이번 실행에서 마지막으로 넘긴 출발 정보. 아직 코스 만들기를 누르지 않았으면 nil.
    private(set) static var current: TripStart?

    /// 마지막으로 고른 권역(UserDefaults에 저장되어 앱을 다시 켜도 남는다).
    static var lastRegion: TravelRegion? {
        UserDefaults.standard.string(forKey: lastRegionKey).flatMap(TravelRegion.init(rawValue:))
    }

    static func save(_ start: TripStart) {
        current = start
        UserDefaults.standard.set(start.region.code, forKey: lastRegionKey)
        NotificationCenter.default.post(name: didChangeNotification, object: start)
    }
}
