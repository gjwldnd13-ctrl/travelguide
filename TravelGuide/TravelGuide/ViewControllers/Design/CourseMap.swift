import MapKit

extension Place {
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

/// 경로선을 그릴 때만 필요한 최소한의 MapKit 대리자. 핀과 선 모양은 MapKit 기본값을 쓴다.
final class CourseMapDelegate: NSObject, MKMapViewDelegate {
    static let shared = CourseMapDelegate()

    func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        guard let polyline = overlay as? MKPolyline else { return MKOverlayRenderer(overlay: overlay) }
        let renderer = MKPolylineRenderer(polyline: polyline)
        renderer.strokeColor = .systemBlue
        renderer.lineWidth = 4
        return renderer
    }
}

extension MKMapView {
    /// 경유지를 기본 핀으로 표시하고 순서대로 선을 잇는다.
    func showCourse(_ places: [Place]) {
        delegate = CourseMapDelegate.shared
        removeAnnotations(annotations)
        removeOverlays(overlays)
        let pins = places.enumerated().map { index, place -> MKPointAnnotation in
            let pin = MKPointAnnotation()
            pin.coordinate = place.coordinate
            pin.title = "\(index + 1). \(place.name)"
            return pin
        }
        addAnnotations(pins)
        guard places.count > 1 else {
            if let place = places.first {
                setRegion(MKCoordinateRegion(center: place.coordinate, latitudinalMeters: 1000, longitudinalMeters: 1000), animated: false)
            }
            return
        }
        addOverlay(MKPolyline(coordinates: places.map(\.coordinate), count: places.count))
        recenterOnCourse()
    }

    /// 이름이 붙은 지점을 기본 핀으로 표시하고 순서대로 선을 잇는다.
    func showStops(_ stops: [(title: String, coordinate: CLLocationCoordinate2D)]) {
        delegate = CourseMapDelegate.shared
        removeAnnotations(annotations)
        removeOverlays(overlays)
        addAnnotations(stops.map { stop -> MKPointAnnotation in
            let pin = MKPointAnnotation()
            pin.coordinate = stop.coordinate
            pin.title = stop.title
            return pin
        })
        let coordinates = stops.map(\.coordinate)
        addOverlay(MKPolyline(coordinates: coordinates, count: coordinates.count))
        recenterOnCourse()
    }

    /// 경로 전체가 화면에 들어오도록 지도 영역을 맞춘다.
    func recenterOnCourse(animated: Bool = true) {
        guard bounds.width > 0, let polyline = overlays.compactMap({ $0 as? MKPolyline }).first else { return }
        setVisibleMapRect(polyline.boundingMapRect, edgePadding: UIEdgeInsets(top: 60, left: 60, bottom: 50, right: 60), animated: animated)
    }
}

/// 크기가 정해진 뒤에 경로에 맞춰 영역을 잡는 지도. 레이아웃 전에는 크기가 0이라 영역을 맞출 수 없다.
final class CourseMapView: MKMapView {
    private var fittedSize: CGSize = .zero

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.size != fittedSize, bounds.width > 0 else { return }
        fittedSize = bounds.size
        recenterOnCourse(animated: false)
    }
}
