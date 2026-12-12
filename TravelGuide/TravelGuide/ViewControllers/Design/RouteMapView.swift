import UIKit

/// 일러스트 지도 위에 경유지 핀과 이동 경로선을 그리는 뷰. 시안의 "시연 경로"에 해당한다.
final class RouteMapView: UIView {
    var stops: [JejuPlace] = [] { didSet { rebuildPins() } }
    var transport = "자동차" { didSet { setNeedsLayout() } }
    var lineColor = UIColor(hex: 0xE8731F)
    var pinColor = UIColor(hex: 0xF29A55) { didSet { rebuildPins() } }
    var pinTextColor = UIColor(hex: 0x2B1A0D)

    private let outline = CAShapeLayer()
    private let line = CAShapeLayer()
    private var pins: [PinView] = []

    init(showsTerrain: Bool) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        if showsTerrain {
            let image = UIImageView(image: UIImage(named: "ArtTerrain"))
            image.contentMode = .scaleAspectFill
            image.translatesAutoresizingMaskIntoConstraints = false
            addSubview(image)
            NSLayoutConstraint.activate([
                image.topAnchor.constraint(equalTo: topAnchor), image.bottomAnchor.constraint(equalTo: bottomAnchor),
                image.leadingAnchor.constraint(equalTo: leadingAnchor), image.trailingAnchor.constraint(equalTo: trailingAnchor),
            ])
            clipsToBounds = true
        }
        for shape in [outline, line] {
            shape.fillColor = nil
            shape.lineCap = .round
            shape.lineJoin = .round
            layer.addSublayer(shape)
        }
        outline.strokeColor = UIColor(hex: 0x142035, alpha: 0.73).cgColor
        outline.lineWidth = 8
        line.lineWidth = 4
        isAccessibilityElement = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func rebuildPins() {
        pins.forEach { $0.removeFromSuperview() }
        pins = stops.enumerated().map { index, place in
            let pin = PinView(index: index + 1, place: place, color: pinColor, textColor: pinTextColor)
            addSubview(pin)
            return pin
        }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let points = stops.map { CGPoint(x: $0.point.x * bounds.width / 100, y: $0.point.y * bounds.height / 100) }
        for (pin, point) in zip(pins, points) {
            pin.bounds = CGRect(origin: .zero, size: PinView.size)
            pin.center = CGPoint(x: point.x, y: point.y - PinView.size.height / 2 + PinView.circleCenterY)
        }

        let bend: CGFloat = ["도보": -28, "버스": 27, "자전거": -12][transport] ?? 14
        let path = UIBezierPath()
        if let first = points.first {
            path.move(to: first)
            for (index, point) in points.enumerated().dropFirst() {
                let previous = points[index - 1]
                path.addQuadCurve(to: point, controlPoint: CGPoint(x: (previous.x + point.x) / 2, y: (previous.y + point.y) / 2 + bend))
            }
        }
        outline.path = path.cgPath
        line.path = path.cgPath
        line.strokeColor = lineColor.cgColor
        let dash: [NSNumber]? = ["도보": [3, 6], "자전거": [7, 4], "버스": [10, 4]][transport]?.map { NSNumber(value: $0) }
        line.lineDashPattern = dash
        outline.lineDashPattern = nil
        // 겹침을 줄이려고 핀이 선 위에 오도록 맨 앞으로 올린다.
        pins.forEach { bringSubviewToFront($0) }
    }
}

/// 번호 원 위에 사진 썸네일, 아래에 장소 이름을 겹친 지도 핀.
final class PinView: UIView {
    static let size = CGSize(width: 130, height: 112)
    /// 핀 뷰 안에서 번호 원 중심의 y 위치.
    static let circleCenterY: CGFloat = 66

    init(index: Int, place: JejuPlace, color: UIColor, textColor: UIColor) {
        super.init(frame: CGRect(origin: .zero, size: Self.size))

        let thumb = UIImageView(image: place.image)
        thumb.contentMode = .scaleAspectFill
        thumb.clipsToBounds = true
        thumb.layer.cornerRadius = 9
        thumb.layer.borderWidth = 2
        thumb.layer.borderColor = UIColor.white.cgColor
        thumb.frame = CGRect(x: Self.size.width / 2 - 20, y: 22, width: 40, height: 36)
        addSubview(thumb)

        if let benefit = place.benefit {
            let mark = UILabel()
            mark.text = "● \(benefit.label)"
            mark.font = .systemFont(ofSize: 11, weight: .heavy)
            mark.textColor = UIColor(hex: 0xA6E37A)
            mark.textAlignment = .center
            mark.layer.shadowColor = UIColor.black.cgColor
            mark.layer.shadowOpacity = 0.8
            mark.layer.shadowRadius = 2
            mark.layer.shadowOffset = .zero
            mark.frame = CGRect(x: 0, y: 4, width: Self.size.width, height: 16)
            addSubview(mark)
        }

        let circle = UILabel()
        circle.text = "\(index)"
        circle.font = .systemFont(ofSize: 15, weight: .heavy)
        circle.textColor = textColor
        circle.textAlignment = .center
        circle.backgroundColor = color
        circle.layer.cornerRadius = 15
        circle.layer.borderWidth = 2
        circle.layer.borderColor = UIColor.white.cgColor
        circle.clipsToBounds = true
        circle.frame = CGRect(x: Self.size.width / 2 - 15, y: Self.circleCenterY - 15, width: 30, height: 30)
        addSubview(circle)

        let name = UILabel()
        name.text = place.name
        name.font = .systemFont(ofSize: 12, weight: .heavy)
        name.textColor = .white
        name.textAlignment = .center
        name.layer.shadowColor = UIColor.black.cgColor
        name.layer.shadowOpacity = 0.9
        name.layer.shadowRadius = 2
        name.layer.shadowOffset = .zero
        name.frame = CGRect(x: 0, y: Self.circleCenterY + 17, width: Self.size.width, height: 16)
        addSubview(name)

        isAccessibilityElement = true
        accessibilityLabel = "\(index)번 \(place.name)"
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
