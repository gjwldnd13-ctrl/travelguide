import CoreLocation
import UIKit


final class HomeMapViewController: UIViewController {

    @IBOutlet private weak var headingLabel: UILabel!

    // MARK: 상태

    private enum LocationState: Equatable {
        case locating
        case found(TravelRegion)
        case denied
        case failed
        case outsideJeju
    }

    /// 화면설계서 SC-02: 앱을 열면 항상 제주전역. 권역 선택은 지도·날씨 표시용이다.
    private var selectedRegion: TravelRegion = .all
    private var gpsCoordinate: CLLocationCoordinate2D?
    private var locationState: LocationState = .locating

    private let locationManager = CLLocationManager()

    // MARK: 화면 요소

    private let seaGlowLayer = CAGradientLayer()
    private let mapViewport = UIView()
    private let mapFrame = UIView()
    private let mapImageView = UIImageView(image: UIImage(named: "JejuIslandMap"))
    private var placeLabels: [TravelRegion: UIButton] = [:]

    private let statusLabel = UILabel()
    private let statusIcon = UIImageView()
    private let savedButton = UIButton(type: .system)
    private let regionLabel = UILabel()
    private let dockPanel = UIView()
    private let dockRow = UIStackView()
    private var regionColumn = UIStackView()
    private let chipScroll = UIScrollView()
    private let mapArea = UILayoutGuide()

    /// 세로·가로에서 위치가 달라지는 제약. 나머지 제약은 두 방향이 같이 쓴다.
    private var portraitConstraints: [NSLayoutConstraint] = []
    private var landscapeConstraints: [NSLayoutConstraint] = []

    /// 저장한 코스 개수. 상단 하트 버튼에 보인다.
    /// 저장 기능(저장 화면 담당)이 아직 없어 0으로 둔다. 저장 데이터가 생기면 이 값을 넣어 주면 된다.
    var savedCourseCount = 0 {
        didSet { updateSavedButton() }
    }

    private let weatherCard = UIView()
    private let chipStack = UIStackView()
    private var chips: [TravelRegion: UIButton] = [:]
    private let courseButton = UIButton(type: .system)

    /// 권역을 고르면 그 권역이 화면을 크게 채우도록 확대한다.
    private static let focusZoom: CGFloat = 2.0

    // MARK: 생명주기

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "제주 지도"
        view.subviews.forEach { $0.isHidden = true }
        view.backgroundColor = UIColor(named: "HomeSea")

        buildSea()
        buildMap()
        buildTopBar()
        buildWeatherCard()
        buildDock()
        centerMapBetweenWeatherAndDock()
        buildOrientationConstraints()
        updateLayerColors()
        applyOrientationLayout()

        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in
            self.updateLayerColors()
        }
        registerForTraitChanges([UITraitVerticalSizeClass.self]) { (self: Self, _) in
            self.applyOrientationLayout()
        }

        render(animated: false)
        startLocation()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        // 메인 지도에서는 하단 탭바를 숨긴다. 다른 화면으로 가면 다시 보인다.
        tabBarController?.setTabBarHidden(true, animated: animated)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        tabBarController?.setTabBarHidden(false, animated: animated)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        seaGlowLayer.frame = view.bounds
        applyCamera()
        if needsInitialChipScroll, let chip = chips[selectedRegion], chip.bounds.width > 0 {
            needsInitialChipScroll = false
            scrollSelectedChipIntoView(animated: false)
        }
    }

    private var needsInitialChipScroll = true

    // MARK: 화면 만들기

    private func buildSea() {
        seaGlowLayer.type = .radial
        seaGlowLayer.startPoint = CGPoint(x: 0.48, y: 0.42)
        seaGlowLayer.endPoint = CGPoint(x: 1.15, y: 0.95)
        view.layer.insertSublayer(seaGlowLayer, at: 0)
    }

    /// CALayer 색(CGColor)은 라이트·다크 전환 때 저절로 바뀌지 않으므로 여기서 다시 칠한다.
    private func updateLayerColors() {
        let glow = UIColor(named: "HomeSeaGlow")?.resolvedColor(with: traitCollection) ?? .clear
        seaGlowLayer.colors = [glow.cgColor, glow.withAlphaComponent(0).cgColor]
        weatherCard.layer.borderColor = UIColor(named: "HomeOutline")?.resolvedColor(with: traitCollection).cgColor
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

        NSLayoutConstraint.activate([
            mapViewport.topAnchor.constraint(equalTo: view.topAnchor),
            mapViewport.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            mapViewport.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            mapViewport.bottomAnchor.constraint(equalTo: view.bottomAnchor),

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

    /// 상단: 왼쪽 로고, 오른쪽 저장 바로가기(하트 + 개수).
    /// 라이트·다크 전환 버튼은 두지 않는다. 화면 모드는 기기 설정을 따른다.
    private func buildTopBar() {
        let mark = BrandMarkView()
        let name = UILabel()
        name.attributedText = NSAttributedString(string: "제주사이", attributes: [
            .font: UIFontMetrics(forTextStyle: .title3).scaledFont(for: .systemFont(ofSize: 19, weight: .black), maximumPointSize: 26),
            .kern: -1.1,
        ])
        name.adjustsFontForContentSizeCategory = true
        name.textColor = UIColor(named: "HomeInk")
        let logo = UIStackView(arrangedSubviews: [mark, name])
        logo.translatesAutoresizingMaskIntoConstraints = false
        logo.spacing = 7
        logo.alignment = .center
        logo.isAccessibilityElement = true
        logo.accessibilityLabel = "제주사이"
        logo.accessibilityTraits = .header
        view.addSubview(logo)

        var config = UIButton.Configuration.filled()
        config.cornerStyle = .capsule
        config.baseBackgroundColor = UIColor(named: "HomeGlass")
        config.baseForegroundColor = UIColor(named: "HomeInk")
        config.background.strokeColor = UIColor(named: "HomeOutline")
        config.background.strokeWidth = 1
        config.image = UIImage(systemName: "heart", withConfiguration: UIImage.SymbolConfiguration(weight: .bold))
        config.imagePadding = 6
        config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 14, bottom: 8, trailing: 16)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = UIFontMetrics(forTextStyle: .subheadline)
                .scaledFont(for: .monospacedDigitSystemFont(ofSize: 15, weight: .heavy), maximumPointSize: 22)
            return attributes
        }
        savedButton.configuration = config
        savedButton.translatesAutoresizingMaskIntoConstraints = false
        savedButton.accessibilityHint = "저장 화면으로 이동합니다"
        savedButton.addAction(UIAction { [weak self] _ in self?.openSaved() }, for: .touchUpInside)
        view.addSubview(savedButton)
        updateSavedButton()

        NSLayoutConstraint.activate([
            logo.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            logo.centerYAnchor.constraint(equalTo: savedButton.centerYAnchor),
            logo.trailingAnchor.constraint(lessThanOrEqualTo: savedButton.leadingAnchor, constant: -12),
            savedButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            savedButton.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            savedButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            mark.widthAnchor.constraint(equalToConstant: 28),
            mark.heightAnchor.constraint(equalToConstant: 28),
        ])
    }

    private func updateSavedButton() {
        savedButton.configuration?.title = "\(savedCourseCount)"
        savedButton.accessibilityLabel = "저장한 코스 \(savedCourseCount)개"
    }

    /// 하단 패널 왼쪽: 굵은 권역 이름("서부 · 애월/한림")과 그 아래 작은 위치 문구.
    private func makeRegionColumn() -> UIStackView {
        regionLabel.font = UIFontMetrics(forTextStyle: .headline)
            .scaledFont(for: .systemFont(ofSize: 16, weight: .heavy), maximumPointSize: 24)
        regionLabel.adjustsFontForContentSizeCategory = true
        regionLabel.textColor = UIColor(named: "HomeInk")
        regionLabel.numberOfLines = 0

        let column = UIStackView(arrangedSubviews: [regionLabel, makeStatusRow()])
        column.axis = .vertical
        // .leading이면 여러 줄 라벨이 글자 하나 폭까지 줄어든다. 칸 폭을 채우게 둔다.
        column.alignment = .fill
        column.spacing = 3
        column.isAccessibilityElement = true
        column.accessibilityTraits = .updatesFrequently
        return column
    }

    /// 위치 문구(지금 여기 / 직접 고른 권역 / 위치 안내).
    private func makeStatusRow() -> UIStackView {
        statusIcon.tintColor = UIColor(named: "HomeAccent")
        statusIcon.contentMode = .scaleAspectFit
        statusIcon.setContentHuggingPriority(.required, for: .horizontal)
        statusIcon.isAccessibilityElement = false

        statusLabel.font = UIFontMetrics(forTextStyle: .caption1)
            .scaledFont(for: .systemFont(ofSize: 12, weight: .semibold), maximumPointSize: 19)
        statusLabel.adjustsFontForContentSizeCategory = true
        statusLabel.textColor = UIColor(named: "HomeMuted")
        statusLabel.numberOfLines = 0

        let row = UIStackView(arrangedSubviews: [statusIcon, statusLabel])
        row.translatesAutoresizingMaskIntoConstraints = false
        row.spacing = 4
        row.alignment = .center
        statusIcon.widthAnchor.constraint(equalToConstant: 12).isActive = true
        return row
    }

    private func buildDock() {
        let panel = dockPanel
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
        config.image = UIImage(systemName: "arrow.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .bold))
        config.imagePlacement = .trailing
        config.imagePadding = 6
        config.contentInsets = NSDirectionalEdgeInsets(top: 11, leading: 14, bottom: 11, trailing: 14)
        config.titleLineBreakMode = .byTruncatingTail
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = UIFontMetrics(forTextStyle: .subheadline)
                .scaledFont(for: .systemFont(ofSize: 14, weight: .heavy), maximumPointSize: 20)
            return attributes
        }
        courseButton.configuration = config
        courseButton.translatesAutoresizingMaskIntoConstraints = false
        courseButton.addAction(UIAction { [weak self] _ in self?.openThemes() }, for: .touchUpInside)

        regionColumn = makeRegionColumn()
        let row = dockRow
        row.addArrangedSubview(regionColumn)
        row.addArrangedSubview(courseButton)
        row.translatesAutoresizingMaskIntoConstraints = false
        row.alignment = .center
        row.spacing = 12
        courseButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        courseButton.setContentHuggingPriority(.required, for: .horizontal)
        panel.addSubview(row)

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
            // 탭바가 없으므로 패널을 화면 맨 아래까지 깔고, 내용은 홈 인디케이터 위에 둔다.
            panel.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            row.topAnchor.constraint(equalTo: panel.topAnchor, constant: 12),
            // 가로에서 노치에 가려지지 않게 안전 영역 기준으로 둔다(세로에서는 화면 끝과 같다).
            row.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 18),
            row.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -14),
            panel.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            row.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
            courseButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 46),

            chipScroll.heightAnchor.constraint(equalTo: chipStack.heightAnchor, constant: 6),

            chipStack.topAnchor.constraint(equalTo: chipScroll.contentLayoutGuide.topAnchor, constant: 3),
            chipStack.bottomAnchor.constraint(equalTo: chipScroll.contentLayoutGuide.bottomAnchor, constant: -3),
            // 칩 폭 합이 화면보다 좁으면 칩을 늘이지 않고 가운데에 모으고, 넓으면 좌우 12pt 여백으로 스크롤한다.
            chipStack.centerXAnchor.constraint(equalTo: chipScroll.contentLayoutGuide.centerXAnchor),
            chipStack.leadingAnchor.constraint(greaterThanOrEqualTo: chipScroll.contentLayoutGuide.leadingAnchor, constant: 12),
            chipScroll.contentLayoutGuide.widthAnchor.constraint(greaterThanOrEqualTo: chipScroll.frameLayoutGuide.widthAnchor),
            chipScroll.contentLayoutGuide.widthAnchor.constraint(equalTo: chipStack.widthAnchor, constant: 24).withPriority(.defaultHigh),
        ])
    }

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
        // 버튼 이름과 지명이 같으면(한라산) 한 번만 읽는다.
        chip.accessibilityLabel = region.buttonTitle == region.placeName || region == .all
            ? region.placeName
            : "\(region.buttonTitle), \(region.placeName)"
        chip.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        chip.addAction(UIAction { [weak self] _ in self?.pick(region) }, for: .touchUpInside)
        return chip
    }

    private func buildWeatherCard() {
        weatherCard.translatesAutoresizingMaskIntoConstraints = false
        weatherCard.backgroundColor = UIColor(named: "HomeGlass")
        weatherCard.layer.cornerRadius = 13
        weatherCard.layer.borderWidth = 1
        weatherCard.isAccessibilityElement = true
        weatherCard.accessibilityLabel = "평균 기온, 날씨 불러오는 중"
        view.addSubview(weatherCard)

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
            weatherCard.widthAnchor.constraint(greaterThanOrEqualToConstant: 170),
            stack.topAnchor.constraint(equalTo: weatherCard.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: weatherCard.bottomAnchor, constant: -8),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: weatherCard.leadingAnchor, constant: 12),
            stack.centerXAnchor.constraint(equalTo: weatherCard.centerXAnchor),
        ])
    }

    private func centerMapBetweenWeatherAndDock() {
        view.addLayoutGuide(mapArea)
        let widthLimit = mapFrame.widthAnchor.constraint(equalTo: mapArea.widthAnchor, constant: -26)
        widthLimit.priority = .defaultHigh
        NSLayoutConstraint.activate([
            mapFrame.centerXAnchor.constraint(equalTo: mapArea.centerXAnchor),
            mapFrame.centerYAnchor.constraint(equalTo: mapArea.centerYAnchor),
            widthLimit,
            mapFrame.widthAnchor.constraint(lessThanOrEqualTo: mapArea.widthAnchor, constant: -26),
            // 키가 작은 화면에서는 지도를 줄여 날씨 카드·권역 버튼과 겹치지 않게 한다.
            mapFrame.heightAnchor.constraint(lessThanOrEqualTo: mapArea.heightAnchor),
        ])
    }

    /// 세로: 위에서부터 로고·날씨 카드·지도·권역 버튼·하단 패널.
    /// 가로: 지도를 화면 가득 크게, 아래에 얇은 하단바 한 줄(권역 이름 · 권역 버튼 · 코스 버튼).
    private func buildOrientationConstraints() {
        portraitConstraints = [
            weatherCard.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            weatherCard.topAnchor.constraint(equalTo: savedButton.bottomAnchor, constant: 10),
            mapArea.topAnchor.constraint(equalTo: weatherCard.bottomAnchor),
            mapArea.bottomAnchor.constraint(equalTo: chipScroll.topAnchor),
            chipScroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            chipScroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            chipScroll.bottomAnchor.constraint(equalTo: dockPanel.topAnchor, constant: -8),
        ]
        landscapeConstraints = [
            // 날씨 카드는 로고 아래 빈 바다 쪽에 두어 섬을 가리지 않게 한다.
            weatherCard.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            weatherCard.topAnchor.constraint(equalTo: savedButton.bottomAnchor, constant: 6),
            // 지도는 상단 로고 줄 뒤까지 써서 하단바 위를 가득 채운다.
            mapArea.topAnchor.constraint(equalTo: view.topAnchor, constant: 6),
            mapArea.bottomAnchor.constraint(equalTo: dockPanel.topAnchor, constant: -2),
            // 권역 버튼은 하단바 안, 권역 이름과 코스 버튼 사이에 놓는다.
            chipScroll.leadingAnchor.constraint(equalTo: regionColumn.trailingAnchor, constant: 12),
            chipScroll.trailingAnchor.constraint(equalTo: courseButton.leadingAnchor, constant: -12),
            chipScroll.centerYAnchor.constraint(equalTo: courseButton.centerYAnchor),
            regionColumn.widthAnchor.constraint(lessThanOrEqualToConstant: 190),
        ]
        NSLayoutConstraint.activate([
            mapArea.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            mapArea.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
        ])
    }

    private var isLandscapeLayout: Bool { traitCollection.verticalSizeClass == .compact }

    private func applyOrientationLayout() {
        let landscape = isLandscapeLayout
        NSLayoutConstraint.deactivate(landscape ? portraitConstraints : landscapeConstraints)
        NSLayoutConstraint.activate(landscape ? landscapeConstraints : portraitConstraints)
        // 가로에서는 권역 이름을 내용 폭만큼만 두어 가운데에 권역 버튼 자리를 만든다.
        dockRow.distribution = landscape ? .equalSpacing : .fill
        needsInitialChipScroll = true
        view.setNeedsLayout()
    }

    // MARK: 권역 선택과 화면 갱신

    private func pick(_ region: TravelRegion) {
        selectedRegion = region
        render(animated: true)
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
        placeLabels.values.forEach { $0.transform = CGAffineTransform(scaleX: 1 / zoom, y: 1 / zoom) }
    }

    private func updateLabels() {
        for (region, label) in placeLabels {
            let isSelected = region == selectedRegion
            label.configuration?.baseBackgroundColor = UIColor(named: isSelected ? "HomeLabelSelected" : "HomeLabel")
            label.configuration?.background.strokeColor = UIColor(named: "HomeLabelBorder")
            label.configuration?.baseForegroundColor = isSelected
                ? UIColor(named: "HomeLabelSelectedText")
                : UIColor(named: "HomeLabelText")
            label.alpha = selectedRegion == .all || isSelected ? 1 : 0.78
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
        // 첫 배치 전에는 viewDidLayoutSubviews에서 한 번 맞춘다.
        if !needsInitialChipScroll {
            scrollSelectedChipIntoView(animated: view.window != nil)
        }
    }

    private func scrollSelectedChipIntoView(animated: Bool) {
        guard let chip = chips[selectedRegion], let scroll = chipStack.superview as? UIScrollView else { return }
        let frame = chip.convert(chip.bounds, to: scroll).insetBy(dx: -12, dy: 0)
        scroll.scrollRectToVisible(frame, animated: animated)
    }

    private func updateStatus() {
        let text: String
        let symbol: String
        switch locationState {
        case .locating:
            text = "현재 위치 확인 중…"
            symbol = "location"
        case .found(let region) where region == selectedRegion:
            text = "지금 여기 · GPS"
            symbol = "location.fill"
        case .found(let region):
            // GPS는 지도를 움직이지 않고 지금 위치만 알려 준다.
            text = "지금 \(region.placeName) · GPS"
            symbol = "location.fill"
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

        // 시안 "권역 선택 후": 제주전역 / 서부 · 애월/한림 / 한라산
        let region = selectedRegion
        regionLabel.text = region == .all || region.buttonTitle == region.placeName
            ? region.buttonTitle
            : "\(region.buttonTitle) · \(region.placeName)"
        regionLabel.superview?.accessibilityLabel = "\(region.placeName), \(text)"
    }

    private func updateCourseButton() {
        // 시안처럼 짧게: "서부 여행 코스 만들기", 제주전역은 "제주 여행 코스 만들기".
        let name = selectedRegion == .all ? "제주" : selectedRegion.buttonTitle
        courseButton.configuration?.title = "\(name) 여행 코스 만들기"
        courseButton.accessibilityLabel = "\(selectedRegion.placeName) 여행 코스 만들기"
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
            // delegate 지정 직후 iOS가 권한 콜백을 한 번 더 부르므로 요청이 겹치지 않게 막는다.
            if gpsCoordinate == nil, !isRequestingLocation {
                isRequestingLocation = true
                locationState = .locating
                locationManager.requestLocation()
            }
        case .denied, .restricted:
            locationState = .denied
            gpsCoordinate = nil
        @unknown default:
            locationState = .failed
        }
        updateStatus()
    }

    private var isRequestingLocation = false

    private func handleLocation(_ coordinate: CLLocationCoordinate2D) {
        isRequestingLocation = false
        guard let region = TravelRegion.nearest(to: coordinate) else {
            gpsCoordinate = nil
            locationState = .outsideJeju
            updateStatus()
            return
        }
        gpsCoordinate = coordinate
        locationState = .found(region)
        updateStatus()
    }

    private func handleLocationError(_ error: Error) {
        isRequestingLocation = false
        guard gpsCoordinate == nil else { return }
        if (error as? CLError)?.code == .denied {
            locationState = .denied
        } else {
            locationState = .failed
        }
        updateStatus()
    }

    // MARK: 다음 화면

    /// 하트 버튼: 하단 탭의 저장 화면으로 옮긴다.
    private func openSaved() {
        guard let tabs = tabBarController,
              let index = tabs.viewControllers?.firstIndex(where: {
                  ($0 as? UINavigationController)?.viewControllers.first?.restorationIdentifier == "saved"
              }) else { return }
        tabs.selectedIndex = index
    }

    /// 화면설계서 SC-02: 코스 추천은 GPS 위치 기준, GPS가 없을 때만 고른 권역(중심 좌표)을 쓴다.
    private var currentTripStart: TripStart {
        if let gpsCoordinate {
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

/// 앱 로고 마크. 시안(jeju-sai-chat-onboarding.html)의 brand-mark를 그대로 그린다.
/// 주황 타일 위에 검은 반원(돌하르방 모자 모양)과 점. 라이트·다크 모두 같은 색이다.
private final class BrandMarkView: UIView {
    private static let orange = UIColor(red: 1.0, green: 0.671, blue: 0.431, alpha: 1)
    private static let ink = UIColor(red: 0.110, green: 0.102, blue: 0.141, alpha: 1)

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = .clear
        isAccessibilityElement = false
        transform = CGAffineTransform(rotationAngle: -8 * .pi / 180)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let box = bounds.insetBy(dx: 0.5, dy: 0.5)
        let w = box.width, h = box.height
        let big = w * 0.38, small = w * 0.16
        let tile = UIBezierPath()
        tile.move(to: CGPoint(x: box.minX + big, y: box.minY))
        tile.addLine(to: CGPoint(x: box.maxX - big, y: box.minY))
        tile.addQuadCurve(to: CGPoint(x: box.maxX, y: box.minY + big), controlPoint: CGPoint(x: box.maxX, y: box.minY))
        tile.addLine(to: CGPoint(x: box.maxX, y: box.maxY - small))
        tile.addQuadCurve(to: CGPoint(x: box.maxX - small, y: box.maxY), controlPoint: CGPoint(x: box.maxX, y: box.maxY))
        tile.addLine(to: CGPoint(x: box.minX + big, y: box.maxY))
        tile.addQuadCurve(to: CGPoint(x: box.minX, y: box.maxY - big), controlPoint: CGPoint(x: box.minX, y: box.maxY))
        tile.addLine(to: CGPoint(x: box.minX, y: box.minY + big))
        tile.addQuadCurve(to: CGPoint(x: box.minX + big, y: box.minY), controlPoint: CGPoint(x: box.minX, y: box.minY))
        tile.close()
        Self.orange.setFill()
        tile.fill()
        Self.ink.setStroke()
        tile.lineWidth = 1
        tile.stroke()

        // 반원: 가운데에서 조금 아래, 살짝 기울임.
        let dome = CGRect(x: -w * 0.28, y: -h * 0.14, width: w * 0.56, height: h * 0.28)
        let domePath = UIBezierPath(roundedRect: dome, byRoundingCorners: [.topLeft, .topRight],
                                    cornerRadii: CGSize(width: dome.width / 2, height: dome.height))
        domePath.apply(CGAffineTransform(rotationAngle: -12 * .pi / 180))
        domePath.apply(CGAffineTransform(translationX: box.midX, y: box.midY + h * 0.08))
        Self.ink.setFill()
        domePath.fill()

        let dot = w * 0.13
        UIBezierPath(ovalIn: CGRect(x: box.maxX - w * 0.22 - dot, y: box.minY + h * 0.22, width: dot, height: dot)).fill()
    }
}
