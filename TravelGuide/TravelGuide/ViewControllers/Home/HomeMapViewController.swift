import CoreLocation
import UIKit

/// 홈(메인 지도) 화면. Home.storyboard의 `home` 화면이 이 클래스를 쓴다. (담당: B · 메인 지도·위치)
///
/// 화면 요소(섬 지도, 지명, 권역 버튼, 하단 바)는 모두 코드로 만들고 Auto Layout 제약도 코드로 건다.
/// 스토리보드에 남아 있는 예전 버튼과 segue는 지우지 않고 화면에서만 숨긴다.
final class HomeMapViewController: UIViewController {
    /// 스토리보드 home 화면의 기존 outlet 연결을 받기 위한 자리. 이 프로퍼티가 없으면 화면을 열 때 앱이 멈춘다.
    @IBOutlet private weak var headingLabel: UILabel!

    // MARK: 상태

    private enum LocationState: Equatable {
        case locating
        case found(TravelRegion)
        case denied
        case failed
        case outsideJeju
    }

    private var selectedRegion: TravelRegion = TripStartStore.lastRegion ?? .all
    private var gpsCoordinate: CLLocationCoordinate2D?
    private var gpsRegion: TravelRegion?
    private var locationState: LocationState = .locating
    /// 사용자가 버튼이나 지명을 직접 누른 뒤에는 늦게 도착한 GPS 결과로 선택을 바꾸지 않는다.
    private var userPickedRegion = false

    private let locationManager = CLLocationManager()

    // MARK: 화면 요소

    private let seaGlowLayer = CAGradientLayer()
    private let mapViewport = UIView()
    private let mapFrame = UIView()
    private let mapImageView = UIImageView(image: UIImage(named: "JejuIslandMap"))
    private var placeLabels: [TravelRegion: UIButton] = [:]

    private let statusLabel = UILabel()
    private let statusIcon = UIImageView()
    private let statusPill = UIView()

    private let weatherCard = UIView()
    private let chipStack = UIStackView()
    private var chips: [TravelRegion: UIButton] = [:]
    private let courseButton = UIButton(type: .system)

    private static let focusZoom: CGFloat = 1.37

    // MARK: 생명주기

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "제주 지도"
        view.subviews.forEach { $0.isHidden = true }
        view.backgroundColor = UIColor(named: "HomeSea")

        buildSea()
        buildMap()
        buildStatus()
        buildDock()
        buildWeatherCard()
        centerMapBetweenStatusAndDock()

        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in
            self.updateSeaGlowColors()
        }

        render(animated: false)
        startLocation()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        seaGlowLayer.frame = view.bounds
        applyCamera()
    }

    // MARK: 화면 만들기

    private func buildSea() {
        seaGlowLayer.type = .radial
        seaGlowLayer.startPoint = CGPoint(x: 0.48, y: 0.42)
        seaGlowLayer.endPoint = CGPoint(x: 1.15, y: 0.95)
        view.layer.insertSublayer(seaGlowLayer, at: 0)
        updateSeaGlowColors()
    }

    private func updateSeaGlowColors() {
        let glow = UIColor(named: "HomeSeaGlow")?.resolvedColor(with: traitCollection) ?? .clear
        seaGlowLayer.colors = [glow.cgColor, glow.withAlphaComponent(0).cgColor]
    }

    private func buildMap() {
        mapViewport.translatesAutoresizingMaskIntoConstraints = false
        mapViewport.clipsToBounds = true
        view.addSubview(mapViewport)

        mapFrame.translatesAutoresizingMaskIntoConstraints = false
        mapViewport.addSubview(mapFrame)

        mapImageView.translatesAutoresizingMaskIntoConstraints = false
        mapImageView.contentMode = .scaleAspectFit
        mapImageView.isAccessibilityElement = true
        mapImageView.accessibilityLabel = "제주 일러스트 지도"
        mapFrame.addSubview(mapImageView)

        let widthLimit = mapFrame.widthAnchor.constraint(equalTo: mapViewport.widthAnchor, constant: -26)
        widthLimit.priority = .defaultHigh
        NSLayoutConstraint.activate([
            mapViewport.topAnchor.constraint(equalTo: view.topAnchor),
            mapViewport.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            mapViewport.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            mapViewport.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            mapFrame.centerXAnchor.constraint(equalTo: mapViewport.centerXAnchor),
            widthLimit,
            mapFrame.widthAnchor.constraint(lessThanOrEqualTo: mapViewport.widthAnchor, constant: -26),
            mapFrame.heightAnchor.constraint(equalTo: mapFrame.widthAnchor, multiplier: 2.0 / 3.0),

            mapImageView.topAnchor.constraint(equalTo: mapFrame.topAnchor),
            mapImageView.leadingAnchor.constraint(equalTo: mapFrame.leadingAnchor),
            mapImageView.trailingAnchor.constraint(equalTo: mapFrame.trailingAnchor),
            mapImageView.bottomAnchor.constraint(equalTo: mapFrame.bottomAnchor),
        ])

        for region in TravelRegion.areas {
            guard let anchor = region.mapAnchor else { continue }
            let label = makePlaceLabel(for: region)
            mapFrame.addSubview(label)
            placeLabels[region] = label
            // 지도 이미지 기준 비율 위치에 놓는다. 지도와 함께 확대·이동한다.
            NSLayoutConstraint.activate([
                NSLayoutConstraint(item: label, attribute: .centerX, relatedBy: .equal,
                                   toItem: mapFrame, attribute: .trailing, multiplier: anchor.x, constant: 0),
                NSLayoutConstraint(item: label, attribute: .centerY, relatedBy: .equal,
                                   toItem: mapFrame, attribute: .bottom, multiplier: anchor.y, constant: 0),
            ])
        }
    }

    private func makePlaceLabel(for region: TravelRegion) -> UIButton {
        var config = UIButton.Configuration.filled()
        config.cornerStyle = .capsule
        config.contentInsets = NSDirectionalEdgeInsets(top: 5, leading: 10, bottom: 5, trailing: 10)
        config.background.strokeWidth = 1
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = UIFontMetrics(forTextStyle: .caption1)
                .scaledFont(for: .systemFont(ofSize: 12, weight: .bold), maximumPointSize: 18)
            return attributes
        }
        config.title = region.placeName
        let button = UIButton(configuration: config)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.accessibilityLabel = "\(region.placeName) 권역 고르기"
        button.layer.shadowColor = UIColor.black.cgColor
        button.layer.shadowOpacity = 0.18
        button.layer.shadowRadius = 4
        button.layer.shadowOffset = CGSize(width: 0, height: 2)
        button.addAction(UIAction { [weak self] _ in self?.pick(region) }, for: .touchUpInside)
        return button
    }

    private func buildStatus() {
        statusPill.translatesAutoresizingMaskIntoConstraints = false
        statusPill.backgroundColor = UIColor(named: "HomeGlass")
        statusPill.layer.cornerRadius = 18
        statusPill.layer.borderWidth = 1
        statusPill.layer.borderColor = UIColor(named: "HomeOutline")?.cgColor
        statusPill.isAccessibilityElement = true
        statusPill.accessibilityTraits = .updatesFrequently
        view.addSubview(statusPill)

        statusIcon.translatesAutoresizingMaskIntoConstraints = false
        statusIcon.tintColor = UIColor(named: "HomeAccent")
        statusIcon.contentMode = .scaleAspectFit
        statusIcon.setContentHuggingPriority(.required, for: .horizontal)

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = UIFontMetrics(forTextStyle: .subheadline)
            .scaledFont(for: .systemFont(ofSize: 15, weight: .bold), maximumPointSize: 22)
        statusLabel.adjustsFontForContentSizeCategory = true
        statusLabel.textColor = UIColor(named: "HomeInk")
        statusLabel.numberOfLines = 0

        let row = UIStackView(arrangedSubviews: [statusIcon, statusLabel])
        row.translatesAutoresizingMaskIntoConstraints = false
        row.spacing = 7
        row.alignment = .center
        statusPill.addSubview(row)

        NSLayoutConstraint.activate([
            statusPill.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            statusPill.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            statusPill.leadingAnchor.constraint(greaterThanOrEqualTo: view.layoutMarginsGuide.leadingAnchor),
            statusPill.heightAnchor.constraint(greaterThanOrEqualToConstant: 36),
            row.topAnchor.constraint(equalTo: statusPill.topAnchor, constant: 8),
            row.bottomAnchor.constraint(equalTo: statusPill.bottomAnchor, constant: -8),
            row.leadingAnchor.constraint(equalTo: statusPill.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: statusPill.trailingAnchor, constant: -16),
            statusIcon.widthAnchor.constraint(equalToConstant: 16),
        ])
    }

    private func buildDock() {
        let panel = UIView()
        panel.translatesAutoresizingMaskIntoConstraints = false
        panel.backgroundColor = UIColor(named: "HomePanel")
        panel.layer.cornerRadius = 19
        panel.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        panel.layer.shadowColor = UIColor.black.cgColor
        panel.layer.shadowOpacity = 0.1
        panel.layer.shadowRadius = 11
        panel.layer.shadowOffset = CGSize(width: 0, height: -6)
        view.addSubview(panel)

        var config = UIButton.Configuration.filled()
        config.baseBackgroundColor = UIColor(named: "HomeAction")
        config.baseForegroundColor = .white
        config.cornerStyle = .large
        config.image = UIImage(systemName: "arrow.right")
        config.imagePlacement = .trailing
        config.imagePadding = 8
        config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16)
        config.titleLineBreakMode = .byTruncatingTail
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = UIFontMetrics(forTextStyle: .headline)
                .scaledFont(for: .systemFont(ofSize: 16, weight: .heavy), maximumPointSize: 24)
            return attributes
        }
        courseButton.configuration = config
        courseButton.translatesAutoresizingMaskIntoConstraints = false
        courseButton.addAction(UIAction { [weak self] _ in self?.openThemes() }, for: .touchUpInside)
        panel.addSubview(courseButton)

        let chipScroll = UIScrollView()
        chipScroll.translatesAutoresizingMaskIntoConstraints = false
        chipScroll.showsHorizontalScrollIndicator = false
        chipScroll.alwaysBounceHorizontal = true
        view.addSubview(chipScroll)

        chipStack.translatesAutoresizingMaskIntoConstraints = false
        chipStack.spacing = 6
        chipStack.accessibilityLabel = "제주 여행 권역"
        chipScroll.addSubview(chipStack)

        for region in TravelRegion.allCases {
            let chip = makeChip(for: region)
            chipStack.addArrangedSubview(chip)
            chips[region] = chip
        }

        NSLayoutConstraint.activate([
            panel.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            panel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),

            courseButton.topAnchor.constraint(equalTo: panel.topAnchor, constant: 10),
            courseButton.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 14),
            courseButton.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -14),
            courseButton.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -12),
            courseButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 48),

            chipScroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            chipScroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            chipScroll.bottomAnchor.constraint(equalTo: panel.topAnchor, constant: -8),
            chipScroll.heightAnchor.constraint(equalTo: chipStack.heightAnchor, constant: 6),

            chipStack.topAnchor.constraint(equalTo: chipScroll.contentLayoutGuide.topAnchor, constant: 3),
            chipStack.bottomAnchor.constraint(equalTo: chipScroll.contentLayoutGuide.bottomAnchor, constant: -3),
            chipStack.leadingAnchor.constraint(equalTo: chipScroll.contentLayoutGuide.leadingAnchor, constant: 12),
            chipStack.trailingAnchor.constraint(equalTo: chipScroll.contentLayoutGuide.trailingAnchor, constant: -12),
            // 버튼이 화면보다 좁으면 가운데, 넓으면 가로로 밀어서 본다.
            chipStack.centerXAnchor.constraint(equalTo: chipScroll.frameLayoutGuide.centerXAnchor).withPriority(.defaultLow),
            chipStack.widthAnchor.constraint(greaterThanOrEqualTo: chipScroll.frameLayoutGuide.widthAnchor, constant: -24),
        ])
        dockTop = chipScroll.topAnchor
    }

    private var dockTop: NSLayoutYAxisAnchor?

    private func makeChip(for region: TravelRegion) -> UIButton {
        var config = UIButton.Configuration.filled()
        config.cornerStyle = .capsule
        config.contentInsets = NSDirectionalEdgeInsets(top: 9, leading: 14, bottom: 9, trailing: 14)
        config.background.strokeWidth = 1
        config.title = region.buttonTitle
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = UIFontMetrics(forTextStyle: .subheadline)
                .scaledFont(for: .systemFont(ofSize: 15, weight: .bold), maximumPointSize: 22)
            return attributes
        }
        let chip = UIButton(configuration: config)
        chip.accessibilityLabel = region == .all ? "제주 전역" : "\(region.buttonTitle), \(region.placeName)"
        chip.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        chip.addAction(UIAction { [weak self] _ in self?.pick(region) }, for: .touchUpInside)
        return chip
    }

    private func buildWeatherCard() {
        weatherCard.translatesAutoresizingMaskIntoConstraints = false
        weatherCard.backgroundColor = UIColor(named: "HomeGlass")
        weatherCard.layer.cornerRadius = 13
        weatherCard.layer.borderWidth = 1
        weatherCard.layer.borderColor = UIColor(named: "HomeOutline")?.cgColor
        weatherCard.isAccessibilityElement = true
        weatherCard.accessibilityLabel = "평균 기온, 날씨 불러오는 중"
        view.addSubview(weatherCard)

        // 날씨 API는 D 담당. 연결 전까지 자리만 둔다.
        let title = UILabel()
        title.text = "평균 기온"
        title.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(for: .systemFont(ofSize: 12, weight: .heavy))
        title.adjustsFontForContentSizeCategory = true
        title.textColor = UIColor(named: "HomeInk")

        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.color = UIColor(named: "HomeMuted")
        spinner.startAnimating()

        let value = UILabel()
        value.text = "날씨 불러오는 중"
        value.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(for: .systemFont(ofSize: 13, weight: .semibold))
        value.adjustsFontForContentSizeCategory = true
        value.textColor = UIColor(named: "HomeMuted")

        let row = UIStackView(arrangedSubviews: [spinner, value])
        row.spacing = 6
        let stack = UIStackView(arrangedSubviews: [title, row])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 3
        stack.translatesAutoresizingMaskIntoConstraints = false
        weatherCard.addSubview(stack)

        NSLayoutConstraint.activate([
            weatherCard.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            weatherCard.bottomAnchor.constraint(equalTo: dockTop ?? view.safeAreaLayoutGuide.bottomAnchor, constant: -14),
            weatherCard.widthAnchor.constraint(greaterThanOrEqualToConstant: 170),
            stack.topAnchor.constraint(equalTo: weatherCard.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: weatherCard.bottomAnchor, constant: -8),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: weatherCard.leadingAnchor, constant: 12),
            stack.centerXAnchor.constraint(equalTo: weatherCard.centerXAnchor),
        ])
    }

    /// 지도는 위쪽 위치 안내와 아래쪽 날씨 카드 사이 빈 공간의 가운데에 둔다.
    private func centerMapBetweenStatusAndDock() {
        let mapArea = UILayoutGuide()
        view.addLayoutGuide(mapArea)
        NSLayoutConstraint.activate([
            mapArea.topAnchor.constraint(equalTo: statusPill.bottomAnchor),
            mapArea.bottomAnchor.constraint(equalTo: weatherCard.topAnchor),
            mapFrame.centerYAnchor.constraint(equalTo: mapArea.centerYAnchor),
        ])
    }

    // MARK: 권역 선택과 화면 갱신

    private func pick(_ region: TravelRegion) {
        userPickedRegion = true
        selectedRegion = region
        render(animated: true)
    }

    private func select(_ region: TravelRegion, animated: Bool) {
        selectedRegion = region
        render(animated: animated)
    }

    private func render(animated: Bool) {
        let update = {
            self.applyCamera()
            self.updateLabels()
        }
        if animated, !UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.45, delay: 0, usingSpringWithDamping: 0.86,
                           initialSpringVelocity: 0.3, options: [.beginFromCurrentState, .allowUserInteraction],
                           animations: update)
        } else {
            update()
        }
        updateChips()
        updateStatus()
        updateCourseButton()
    }

    /// 고른 권역 쪽으로 지도를 확대·이동한다. 계산은 시안(focusMapRegion)과 같다.
    private func applyCamera() {
        let size = mapFrame.bounds.size
        guard size.width > 0, let anchor = selectedRegion.mapAnchor else {
            mapFrame.transform = .identity
            placeLabels.values.forEach { $0.transform = .identity }
            return
        }
        let zoom = Self.focusZoom
        let dx = (0.5 - anchor.x) * size.width * zoom
        let dy = (0.5 - anchor.y) * size.height * zoom
        mapFrame.transform = CGAffineTransform(translationX: dx, y: dy).scaledBy(x: zoom, y: zoom)
        // 지명 글자는 지도와 함께 커지지 않게 되돌린다.
        placeLabels.values.forEach { $0.transform = CGAffineTransform(scaleX: 1 / zoom, y: 1 / zoom) }
    }

    private func updateLabels() {
        for (region, label) in placeLabels {
            let isSelected = region == selectedRegion
            label.configuration?.baseBackgroundColor = UIColor(named: isSelected ? "HomeLabelSelected" : "HomeLabel")
            label.configuration?.background.strokeColor = UIColor(named: "HomeLabelBorder")
            label.configuration?.baseForegroundColor = isSelected
                ? UIColor(red: 0.15, green: 0.21, blue: 0.16, alpha: 1)
                : UIColor(named: "HomeLabelText")
            label.alpha = selectedRegion == .all || isSelected ? 1 : 0.78
            label.isSelected = isSelected
            label.accessibilityTraits = isSelected ? [.button, .selected] : .button
        }
    }

    private func updateChips() {
        for (region, chip) in chips {
            let isSelected = region == selectedRegion
            chip.configuration?.baseBackgroundColor = UIColor(named: isSelected ? "HomeAccent" : "HomeGlass")
            chip.configuration?.baseForegroundColor = isSelected ? .white : UIColor(named: "HomeInk")
            chip.configuration?.background.strokeColor = isSelected ? UIColor(named: "HomeAccent") : UIColor(named: "HomeOutline")
            chip.accessibilityTraits = isSelected ? [.button, .selected] : .button
        }
        scrollSelectedChipIntoView()
    }

    /// 고른 권역 버튼이 화면 밖에 있으면 보이도록 가로로 민다.
    private func scrollSelectedChipIntoView() {
        guard let chip = chips[selectedRegion], let scroll = chipStack.superview as? UIScrollView else { return }
        view.layoutIfNeeded()
        let frame = chip.convert(chip.bounds, to: scroll).insetBy(dx: -12, dy: 0)
        scroll.scrollRectToVisible(frame, animated: view.window != nil)
    }

    private func updateStatus() {
        let text: String
        let symbol: String
        switch locationState {
        case .locating:
            text = "현재 위치 확인 중…"
            symbol = "location"
        case .found(let region) where region == selectedRegion:
            text = "지금 \(region.placeName)"
            symbol = "location.fill"
        case .found:
            text = "고른 권역 · \(selectedRegion.placeName)"
            symbol = "hand.tap"
        case .denied:
            text = "위치 권한이 꺼져 있어요. 권역을 직접 골라 주세요"
            symbol = "location.slash"
        case .failed:
            text = "현재 위치를 찾지 못했어요. 권역을 직접 골라 주세요"
            symbol = "location.slash"
        case .outsideJeju:
            text = "지금 제주 밖이에요. 권역을 직접 골라 주세요"
            symbol = "mappin.slash"
        }
        statusLabel.text = text
        statusIcon.image = UIImage(systemName: symbol)
        statusPill.accessibilityLabel = text
    }

    private func updateCourseButton() {
        courseButton.configuration?.title = "\(selectedRegion.placeName) 여행 코스 만들기"
    }

    // MARK: 위치

    private func startLocation() {
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        handleAuthorization(locationManager.authorizationStatus)
    }

    private func handleAuthorization(_ status: CLAuthorizationStatus) {
        switch status {
        case .notDetermined:
            locationState = .locating
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            if gpsCoordinate == nil {
                locationState = .locating
                locationManager.requestLocation()
            }
        case .denied, .restricted:
            locationState = .denied
            gpsCoordinate = nil
            gpsRegion = nil
        @unknown default:
            locationState = .failed
        }
        updateStatus()
    }

    private func handleLocation(_ coordinate: CLLocationCoordinate2D) {
        guard let region = TravelRegion.nearest(to: coordinate) else {
            gpsCoordinate = nil
            gpsRegion = nil
            locationState = .outsideJeju
            updateStatus()
            return
        }
        gpsCoordinate = coordinate
        gpsRegion = region
        locationState = .found(region)
        if userPickedRegion {
            updateStatus()
        } else {
            select(region, animated: true)
        }
    }

    private func handleLocationError(_ error: Error) {
        guard gpsCoordinate == nil else { return }
        if (error as? CLError)?.code == .denied {
            locationState = .denied
        } else {
            locationState = .failed
        }
        updateStatus()
    }

    // MARK: 다음 화면

    /// 지금 고른 권역의 출발 정보. 고른 권역이 GPS로 찾은 권역이면 실제 현재 위치를, 아니면 권역 중심을 쓴다.
    private var currentTripStart: TripStart {
        if let gpsCoordinate, gpsRegion == selectedRegion {
            return TripStart(region: selectedRegion, coordinate: gpsCoordinate, source: .gps)
        }
        return TripStart(region: selectedRegion, coordinate: selectedRegion.center, source: .manual)
    }

    /// 기존 연결과 같은 Home.storyboard의 themes 화면으로 이동한다.
    private func openThemes() {
        let start = currentTripStart
        TripStartStore.save(start)

        guard let destination = storyboard?.instantiateViewController(withIdentifier: "themes") else { return }
        (destination as? TripStartReceiving)?.tripStart = start
        (destination as? ViewController)?.updateHeading("\(start.region.placeName) 여행코스 만들기")
        navigationController?.pushViewController(destination, animated: true)
    }
}

// MARK: - CLLocationManagerDelegate

extension HomeMapViewController: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        MainActor.assumeIsolated { handleAuthorization(status) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let coordinate = locations.last?.coordinate else { return }
        MainActor.assumeIsolated { handleLocation(coordinate) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        MainActor.assumeIsolated { handleLocationError(error) }
    }
}

private extension NSLayoutConstraint {
    func withPriority(_ priority: UILayoutPriority) -> NSLayoutConstraint {
        self.priority = priority
        return self
    }
}
