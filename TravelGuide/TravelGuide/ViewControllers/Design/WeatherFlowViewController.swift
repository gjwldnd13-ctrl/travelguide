import UIKit

/// 비, 눈, 바람 같은 날씨 입자를 사진 위에 흘려 보내는 뷰.
final class WeatherEffectView: UIView {
    private let emitter = CAEmitterLayer()
    private let tint = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        translatesAutoresizingMaskIntoConstraints = false
        tint.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tint)
        NSLayoutConstraint.activate([
            tint.topAnchor.constraint(equalTo: topAnchor), tint.bottomAnchor.constraint(equalTo: bottomAnchor),
            tint.leadingAnchor.constraint(equalTo: leadingAnchor), tint.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
        layer.addSublayer(emitter)
        emitter.emitterShape = .line
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        emitter.frame = bounds
        emitter.emitterPosition = CGPoint(x: bounds.midX, y: -20)
        emitter.emitterSize = CGSize(width: bounds.width * 1.3, height: 1)
    }

    func apply(_ sky: JejuWeatherPreview.Sky) {
        emitter.birthRate = 1
        switch sky {
        case .rain:
            tint.backgroundColor = UIColor(hex: 0x0E1B2E, alpha: 0.32)
            emitter.emitterCells = [cell(image: Self.streak(), rate: 38, velocity: 620, lifetime: 1.6, angle: .pi - 0.18, scale: 1)]
        case .wind:
            tint.backgroundColor = UIColor(hex: 0x0E1B2E, alpha: 0.18)
            emitter.emitterCells = [cell(image: Self.streak(), rate: 10, velocity: 760, lifetime: 1.3, angle: .pi - 0.9, scale: 1.6)]
        case .snow:
            tint.backgroundColor = UIColor(hex: 0xDDE8F2, alpha: 0.22)
            emitter.emitterCells = [cell(image: Self.dot(), rate: 26, velocity: 90, lifetime: 9, angle: .pi - 0.2, scale: 1)]
        case .cloud:
            tint.backgroundColor = UIColor(hex: 0x2A3644, alpha: 0.2)
            emitter.birthRate = 0
        case .clear:
            tint.backgroundColor = .clear
            emitter.birthRate = 0
        }
    }

    private func cell(image: UIImage?, rate: Float, velocity: CGFloat, lifetime: Float, angle: CGFloat, scale: CGFloat) -> CAEmitterCell {
        let cell = CAEmitterCell()
        cell.contents = image?.cgImage
        cell.birthRate = rate
        cell.lifetime = lifetime
        cell.velocity = velocity
        cell.velocityRange = velocity * 0.25
        cell.emissionLongitude = angle
        cell.emissionRange = 0.06
        // 이미지는 화면 배율로 그려지므로 점 단위 크기로 되돌린다.
        let unit = scale / max(traitCollection.displayScale, 1)
        cell.scale = unit
        cell.scaleRange = unit * 0.3
        cell.alphaRange = 0.35
        return cell
    }

    private static func streak() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 2, height: 18)).image { context in
            UIColor.white.withAlphaComponent(0.75).setFill()
            context.cgContext.fill(CGRect(x: 0, y: 0, width: 2, height: 18))
        }
    }

    private static func dot() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 6, height: 6)).image { _ in
            UIColor.white.setFill()
            UIBezierPath(ovalIn: CGRect(x: 0, y: 0, width: 6, height: 6)).fill()
        }
    }
}

/// 날씨 지도 화면. 지금 날씨를 사진 위에 보여 주고, 시트에서 날씨에 맞는 코스와 장소를 고른다.
final class WeatherFlowViewController: ImmersiveFlowViewController {
    private enum Segue {
        static let planA = "plan-a"
        static let planB = "plan-b"
        static let avoid = "WEA-VC-001-button-3-segue"
        static let enjoy = "places:비 오는 날 즐기기"
        static let rest = "places:비 오는 날 쉬기"
        static let themes = "WEA-VC-001-button-6-segue"
    }

    private var weatherIndex: Int {
        get { JejuSample.weatherIndex }
        set { JejuSample.weatherIndex = newValue }
    }
    private var categoryIndex: Int {
        get { JejuSample.categoryIndex }
        set { JejuSample.categoryIndex = newValue }
    }
    private let effects = WeatherEffectView()
    private let readingLabel = JejuUI.label(size: 26, weight: .heavy, color: .white)
    private let previewLabel = JejuUI.label("날씨 미리보기", size: 14, weight: .semibold, color: .white.withAlphaComponent(0.9))
    private lazy var readingStack = JejuUI.stack(.vertical, spacing: 2, [readingLabel, previewLabel])

    override var palette: FlowPalette { .cool }
    override var trailingButtonSpec: (symbol: String, label: String)? { ("arrow.clockwise", "시연 날씨 전환") }
    override var primaryTitle: String { "지금 날씨 맞춤 코스 보기" }

    private var preview: JejuWeatherPreview { JejuSample.weatherPreviews[weatherIndex] }

    override func viewDidLoad() {
        super.viewDidLoad()
        backgroundImageView.image = UIImage(named: "ArtCoast")
        backgroundContainer.insertSubview(effects, aboveSubview: backgroundImageView)
        NSLayoutConstraint.activate([
            effects.topAnchor.constraint(equalTo: backgroundContainer.topAnchor),
            effects.bottomAnchor.constraint(equalTo: backgroundContainer.bottomAnchor),
            effects.leadingAnchor.constraint(equalTo: backgroundContainer.leadingAnchor),
            effects.trailingAnchor.constraint(equalTo: backgroundContainer.trailingAnchor),
        ])
        view.addSubview(readingStack)
        NSLayoutConstraint.activate([
            readingStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 26),
            readingStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -26),
            readingStack.bottomAnchor.constraint(equalTo: sheet.topAnchor, constant: -18),
        ])
        applyWeather()
    }

    private func applyWeather() {
        let current = preview
        eyebrowLabel.text = "날씨 지도 · 제주 현지 위치 기반"
        titleLabel.text = current.headline
        readingLabel.text = "\(current.temperature)°C · \(current.detail)"
        effects.apply(current.sky)
        reloadSheet()
    }

    override func trailingTapped() {
        weatherIndex = (weatherIndex + 1) % JejuSample.weatherPreviews.count
        applyWeather()
    }

    override func primaryTapped() { go(preview.plan == "B" ? Segue.planB : Segue.planA) }

    override func sheetStateChanged(_ expanded: Bool) {
        super.sheetStateChanged(expanded)
        readingStack.alpha = expanded ? 0 : 1
    }

    // MARK: 시트 내용

    override func buildSheetContent() -> [UIView] {
        let current = preview
        let category = JejuSample.weatherCategories[categoryIndex]
        let candidate = Array(category.planA.prefix(2))
        let ranked = JejuSample.rankedPlaces(active: false)
        let spots = [ranked[0], ranked.first { JejuSample.place($0).art != JejuSample.place(ranked[0]).art } ?? ranked[1]]

        return [
            weatherHeader(current),
            warningButton(current),
            enjoyCard(current),
            avoidRestRow(current),
            categoryRow(),
            candidateCard(category.name, ids: candidate),
            sectionTitle("내 취향의 로컬 발견"),
            JejuUI.stack(.horizontal, spacing: 8, spots.map { id in
                let place = JejuSample.place(id)
                return spotCard(place, detail: "\(place.minutes)분 거리 · 차량 기준") { [weak self] in self?.go(Segue.enjoy) }
            }).distributed(),
        ]
    }

    private func weatherHeader(_ current: JejuWeatherPreview) -> UIView {
        let card = UIView()
        card.layer.cornerRadius = 20
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        let image = UIImageView(image: UIImage(named: "ArtCoast"))
        image.contentMode = .scaleAspectFill
        image.translatesAutoresizingMaskIntoConstraints = false
        let scrim = ScrimView(colors: [UIColor(hex: 0x0A1018, alpha: 0.1), UIColor(hex: 0x0A1018, alpha: 0.6)], locations: [0, 1])
        let location = JejuUI.label("⌖ 제주 현지 위치 기반", size: 13, weight: .bold, color: .white)
        let headline = JejuUI.label(current.headline, size: 28, weight: .heavy, color: .white)
        let reading = JejuUI.label("\(current.temperature)°C · \(current.detail)", size: 15, weight: .bold, color: .white)
        let texts = JejuUI.stack(.vertical, spacing: 4, [location, headline, reading])
        [image, scrim, texts].forEach(card.addSubview)
        NSLayoutConstraint.activate([
            card.heightAnchor.constraint(equalToConstant: 150),
            image.topAnchor.constraint(equalTo: card.topAnchor), image.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            image.leadingAnchor.constraint(equalTo: card.leadingAnchor), image.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            scrim.topAnchor.constraint(equalTo: card.topAnchor), scrim.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            scrim.leadingAnchor.constraint(equalTo: card.leadingAnchor), scrim.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            texts.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            texts.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            texts.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
        ])
        card.isAccessibilityElement = true
        card.accessibilityLabel = "\(current.headline), \(current.temperature)도, \(current.detail)"
        return card
    }

    private func warningButton(_ current: JejuWeatherPreview) -> UIView {
        let text = current.plan == "B" ? "⚠ 해안 산책 대신 실내 코스" : "⚠ 해안 산책과 실내 대체 코스 비교"
        var config = UIButton.Configuration.filled()
        config.baseBackgroundColor = UIColor(hex: 0xFFD27A)
        config.baseForegroundColor = UIColor(hex: 0x4A2C00)
        config.cornerStyle = .large
        config.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14)
        config.image = UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(weight: .bold))
        config.imagePlacement = .trailing
        config.imagePadding = 8
        var title = AttributedString(text)
        title.font = .systemFont(ofSize: 15, weight: .heavy)
        config.attributedTitle = title
        let button = UIButton(configuration: config)
        button.contentHorizontalAlignment = .fill
        button.addAction(UIAction { [weak self] _ in self?.go(Segue.planB) }, for: .touchUpInside)
        return button
    }

    private func enjoyCard(_ current: JejuWeatherPreview) -> UIView {
        let card = UIControl()
        card.layer.cornerRadius = 22
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        let image = UIImageView(image: UIImage(named: "ArtFalls"))
        image.contentMode = .scaleAspectFill
        image.isUserInteractionEnabled = false
        image.translatesAutoresizingMaskIntoConstraints = false
        let scrim = ScrimView(colors: [UIColor(hex: 0x0A1018, alpha: 0), UIColor(hex: 0x0A1018, alpha: 0.7)], locations: [0.3, 1])
        let small = JejuUI.label("즐기기", size: 12, weight: .bold, color: .white.withAlphaComponent(0.9))
        let title = JejuUI.label(current.guide.title, size: 24, weight: .heavy, color: .white, lines: 0)
        let sub = JejuUI.label(current.guide.subtitle, size: 13, color: .white.withAlphaComponent(0.92), lines: 0)
        let texts = JejuUI.stack(.vertical, spacing: 4, [small, title, sub])
        texts.isUserInteractionEnabled = false
        [image, scrim, texts].forEach(card.addSubview)
        NSLayoutConstraint.activate([
            card.heightAnchor.constraint(equalToConstant: 210),
            image.topAnchor.constraint(equalTo: card.topAnchor), image.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            image.leadingAnchor.constraint(equalTo: card.leadingAnchor), image.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            scrim.topAnchor.constraint(equalTo: card.topAnchor), scrim.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            scrim.leadingAnchor.constraint(equalTo: card.leadingAnchor), scrim.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            texts.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
            texts.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18),
            texts.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -18),
        ])
        card.accessibilityLabel = "즐기기, \(current.guide.title), \(current.guide.subtitle)"
        card.addAction(UIAction { [weak self] _ in self?.go(Segue.enjoy) }, for: .touchUpInside)
        return card
    }

    private func avoidRestRow(_ current: JejuWeatherPreview) -> UIView {
        func tile(symbol: String, title: String, text: String, segue: String) -> UIView {
            let control = UIControl()
            control.backgroundColor = palette.option
            control.layer.cornerRadius = 18
            control.layer.borderWidth = 1
            control.layer.borderColor = palette.line.cgColor
            let heading = JejuUI.label("\(symbol) \(title)", size: 16, weight: .heavy, color: palette.ink)
            let arrow = JejuUI.label("›", size: 20, weight: .heavy, color: palette.muted)
            let top = JejuUI.stack(.horizontal, spacing: 4, [heading, UIView(), arrow])
            let body = JejuUI.label(text, size: 12, color: palette.muted, lines: 0)
            let column = JejuUI.stack(.vertical, spacing: 6, [top, body])
            column.isUserInteractionEnabled = false
            control.addSubview(column)
            NSLayoutConstraint.activate([
                column.topAnchor.constraint(equalTo: control.topAnchor, constant: 14),
                column.bottomAnchor.constraint(equalTo: control.bottomAnchor, constant: -14),
                column.leadingAnchor.constraint(equalTo: control.leadingAnchor, constant: 14),
                column.trailingAnchor.constraint(equalTo: control.trailingAnchor, constant: -12),
            ])
            control.accessibilityLabel = "\(title), \(text)"
            control.addAction(UIAction { [weak self] _ in self?.go(segue) }, for: .touchUpInside)
            return control
        }
        return JejuUI.stack(.horizontal, spacing: 10, [
            tile(symbol: "☼", title: "피하기", text: current.guide.avoid, segue: Segue.avoid),
            tile(symbol: "☕", title: "쉬기", text: current.guide.rest, segue: Segue.rest),
        ]).distributed()
    }

    private func categoryRow() -> UIView {
        let buttons = JejuSample.weatherCategories.enumerated().map { index, category in
            let button = OptionButton(title: category.name, palette: palette, height: 44)
            button.isSelected = index == categoryIndex
            button.addAction(UIAction { [weak self] _ in
                self?.categoryIndex = index
                self?.reloadSheet()
            }, for: .touchUpInside)
            return button
        }
        return JejuUI.stack(.horizontal, spacing: 8, buttons).distributed()
    }

    private func candidateCard(_ name: String, ids: [String]) -> UIView {
        let card = UIView()
        card.backgroundColor = palette.card
        card.layer.cornerRadius = 18
        card.layer.borderWidth = 1
        card.layer.borderColor = palette.line.cgColor
        card.clipsToBounds = true
        let first = JejuSample.place(ids[0])
        let image = UIImageView(image: first.image)
        image.contentMode = .scaleAspectFill
        image.clipsToBounds = true
        image.layer.cornerRadius = 12
        image.translatesAutoresizingMaskIntoConstraints = false
        let title = JejuUI.label("\(name) 코스", size: 17, weight: .heavy, color: palette.ink)
        let route = JejuUI.label(ids.map { JejuSample.place($0).name }.joined(separator: " → "), size: 13, color: palette.muted, lines: 0)
        let column = JejuUI.stack(.vertical, spacing: 4, [title, route])
        card.addSubview(image)
        card.addSubview(column)
        NSLayoutConstraint.activate([
            image.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            image.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            image.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),
            image.widthAnchor.constraint(equalToConstant: 96),
            image.heightAnchor.constraint(equalToConstant: 80),
            column.leadingAnchor.constraint(equalTo: image.trailingAnchor, constant: 12),
            column.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            column.centerYAnchor.constraint(equalTo: card.centerYAnchor),
        ])
        card.isAccessibilityElement = true
        card.accessibilityLabel = "\(name) 코스, \(route.text ?? "")"
        return card
    }
}
