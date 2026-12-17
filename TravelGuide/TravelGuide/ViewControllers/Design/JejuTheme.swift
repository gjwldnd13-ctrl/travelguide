import UIKit

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }
}

/// 화면 전환, 조건 선택, 실행 버튼의 공통 색상.
enum ControlColors {
    static let section = UIColor(hex: 0x26296C)
    static let action = UIColor(hex: 0x3049D8)
    static let preference = UIColor(hex: 0x155343)
    static let schedule = UIColor(hex: 0xFFE5C5)
    static let scheduleInk = UIColor(hex: 0x803604)
    static let scheduleBorder = UIColor(hex: 0xC05A12)
    static let facility = UIColor(hex: 0xD6F3E8)
    static let facilityBorder = UIColor(hex: 0x29806A)
    static let courseFooter = UIColor(hex: 0xC24B00)
    static let navigation = UIColor(hex: 0xE6ECFF)
    static let filter = UIColor(light: UIColor(hex: 0xEAF0FF), dark: UIColor(hex: 0x263B60))
    static let filterInk = UIColor(light: UIColor(hex: 0x233FAE), dark: UIColor(hex: 0xCFDCFF))
    static let filterBorder = UIColor(light: UIColor(hex: 0x5069D6), dark: UIColor(hex: 0x95B2FF))
    static let neutral = UIColor(light: UIColor(hex: 0xF3F5F8), dark: UIColor(hex: 0x22333E))

    static func styleFilter(_ config: inout UIButton.Configuration, selected: Bool) {
        config.baseBackgroundColor = selected ? filter : neutral
        config.baseForegroundColor = selected ? filterInk : PagePalette.adaptive.ink
        config.background.strokeColor = selected ? filterBorder : PagePalette.adaptive.line
        config.background.strokeWidth = selected ? 1.5 : 1
    }
}

/// 바텀 시트 화면(발견, 날씨 지도, 코스)이 쓰는 색 모음.
/// `warm`은 로컬 무드, `cool`은 날씨 지도용이다.
struct FlowPalette {
    let sheet: UIColor
    let ink: UIColor
    let muted: UIColor
    let line: UIColor
    let option: UIColor
    let card: UIColor
    let accent: UIColor
    let accentText: UIColor
    let cta: UIColor
    let ctaText: UIColor
    let hero: UIColor

    static let warm = FlowPalette(
        sheet: UIColor(hex: 0xFFFAF0), ink: UIColor(hex: 0x231F2B), muted: UIColor(hex: 0x6E626B),
        line: UIColor(hex: 0xE5D9C8), option: UIColor(hex: 0xF2F4F7), card: UIColor(hex: 0xFCF7F0),
        accent: UIColor(hex: 0x3049D8), accentText: .white,
        cta: ControlColors.action, ctaText: .white, hero: UIColor(hex: 0x26296C))

    static let cool = FlowPalette(
        sheet: UIColor(hex: 0xEEF3FC), ink: UIColor(hex: 0x18293F), muted: UIColor(hex: 0x4E6079),
        line: UIColor(hex: 0xC5D3E8), option: UIColor(hex: 0xDCE6F5), card: UIColor(hex: 0xF7FAFF),
        accent: UIColor(hex: 0xA9D4FF), accentText: UIColor(hex: 0x18293F),
        cta: ControlColors.action, ctaText: .white, hero: UIColor(hex: 0x1F3A68))
}

// 같은 탭을 다시 눌러도 전체 필터로 돌아간다.
final class PlaceTabs: UISegmentedControl {
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        let previous = selectedSegmentIndex
        super.touchesEnded(touches, with: event)
        if selectedSegmentIndex == previous, let touch = touches.first, bounds.contains(touch.location(in: self)) {
            sendActions(for: .valueChanged)
        }
    }
}

enum JejuUI {
    static func placeTabs(_ titles: [String], selected: Int) -> UISegmentedControl {
        let tabs = PlaceTabs(items: titles)
        tabs.selectedSegmentIndex = selected
        tabs.backgroundColor = ControlColors.neutral
        tabs.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 16, weight: .heavy),
                                     .foregroundColor: PagePalette.adaptive.muted], for: .normal)
        tabs.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 16, weight: .heavy)], for: .selected)
        tabs.selectedSegmentTintColor = ControlColors.section
        tabs.heightAnchor.constraint(equalToConstant: 48).isActive = true
        return tabs
    }

    static func placeFilters(_ labels: [String], selected: Int, onSelect: @escaping (Int) -> Void) -> UIView {
        let buttons = labels.enumerated().map { index, title in
            var config = UIButton.Configuration.filled()
            config.cornerStyle = .capsule
            config.contentInsets = .init(top: 6, leading: 13, bottom: 6, trailing: 13)
            var text = AttributedString(title)
            text.font = .systemFont(ofSize: 13, weight: .heavy)
            config.attributedTitle = text
            let button = UIButton(configuration: config)
            let textWidth = (title as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 13, weight: .heavy)]).width
            button.widthAnchor.constraint(equalToConstant: ceil(textWidth) + 28).isActive = true
            button.configurationUpdateHandler = { button in
                guard var style = button.configuration else { return }
                ControlColors.styleFilter(&style, selected: button.isSelected)
                button.configuration = style
            }
            button.isSelected = index == selected
            return button
        }
        let row = JejuUI.stack(.horizontal, spacing: 8, buttons)
        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        scroll.addSubview(row)
        let guide = scroll.contentLayoutGuide
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: guide.leadingAnchor), row.trailingAnchor.constraint(equalTo: guide.trailingAnchor),
            row.topAnchor.constraint(equalTo: guide.topAnchor), row.bottomAnchor.constraint(equalTo: guide.bottomAnchor),
            row.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor),
            scroll.heightAnchor.constraint(equalToConstant: 44)
        ])
        for (index, button) in buttons.enumerated() {
            button.addAction(UIAction { [weak row, weak scroll, weak button] _ in
                guard let row, let scroll, let button else { return }
                for case let chip as UIButton in row.arrangedSubviews { chip.isSelected = chip === button }
                scroll.scrollRectToVisible(button.convert(button.bounds, to: scroll), animated: true)
                onSelect(index)
            }, for: .touchUpInside)
        }
        guard buttons.indices.contains(selected) else { return scroll }
        let selectedButton = buttons[selected]
        DispatchQueue.main.async { [weak scroll, weak selectedButton] in
            guard let scroll, let selectedButton, scroll.window != nil else { return }
            scroll.window?.layoutIfNeeded()
            scroll.scrollRectToVisible(selectedButton.convert(selectedButton.bounds, to: scroll), animated: false)
        }
        return scroll
    }

    static func label(_ text: String = "", size: CGFloat, weight: UIFont.Weight = .regular,
                      color: UIColor, lines: Int = 1) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: size, weight: weight)
        label.textColor = color
        label.numberOfLines = lines
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }

    static func stack(_ axis: NSLayoutConstraint.Axis, spacing: CGFloat = 0, _ views: [UIView] = []) -> UIStackView {
        let stack = UIStackView(arrangedSubviews: views)
        stack.axis = axis
        stack.spacing = spacing
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }

    /// 어두운 반투명 원형 아이콘 버튼. 사진 위 머리글에 쓴다.
    static func circleButton(symbol: String, label: String) -> UIButton {
        var config = UIButton.Configuration.filled()
        config.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .bold))
        config.baseBackgroundColor = UIColor(hex: 0x1B2530, alpha: 0.72)
        config.baseForegroundColor = .white
        config.cornerStyle = .capsule
        let button = UIButton(configuration: config)
        button.accessibilityLabel = label
        button.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([button.widthAnchor.constraint(equalToConstant: 44),
                                     button.heightAnchor.constraint(equalToConstant: 44)])
        return button
    }

    static func cardShadow(_ view: UIView) {
        view.layer.shadowColor = UIColor(hex: 0x1A2D3A).cgColor
        view.layer.shadowOpacity = 0.10
        view.layer.shadowRadius = 8
        view.layer.shadowOffset = CGSize(width: 0, height: 3)
    }
}

/// 선택 상태를 가진 둥근 선택 버튼(칩, 분할 버튼 공통).
final class OptionButton: UIButton {
    enum OptionStyle { case section, plan, filter, preference, schedule, facility }
    private let optionStyle: OptionStyle
    private let palette: FlowPalette
    private let titleText: String
    private let fontSize: CGFloat

    init(title: String, palette: FlowPalette, role: OptionStyle = .filter, height: CGFloat = 42, fontSize: CGFloat = 14) {
        self.optionStyle = role
        self.palette = palette
        self.titleText = title
        self.fontSize = fontSize
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(equalToConstant: height).isActive = true
        isSelected = false
        applyStyle()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var isSelected: Bool {
        didSet { applyStyle() }
    }

    private func applyStyle() {
        var config = UIButton.Configuration.filled()
        config.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8)
        config.titleAlignment = .center
        switch optionStyle {
        case .plan:
            config.cornerStyle = .fixed
            config.background.cornerRadius = 12
            config.baseBackgroundColor = isSelected ? .white : ControlColors.section
            config.baseForegroundColor = isSelected ? ControlColors.section : .white
            config.background.strokeColor = isSelected ? ControlColors.action : ControlColors.section
            config.background.strokeWidth = isSelected ? 2 : 1
        case .section, .preference:
            let fill = optionStyle == .preference ? ControlColors.preference : ControlColors.section
            config.cornerStyle = .fixed
            config.background.cornerRadius = 12
            config.baseBackgroundColor = isSelected ? fill : palette.option
            config.baseForegroundColor = isSelected ? .white : palette.ink
            config.background.strokeColor = isSelected ? fill : palette.line
            config.background.strokeWidth = 1
        case .schedule, .facility:
            let time = optionStyle == .schedule
            config.cornerStyle = .capsule
            config.baseBackgroundColor = time ? ControlColors.schedule : ControlColors.facility
            config.baseForegroundColor = time ? ControlColors.scheduleInk : ControlColors.preference
            config.background.strokeColor = time ? ControlColors.scheduleBorder : ControlColors.facilityBorder
            config.background.strokeWidth = 2
            if !isSelected {
                config.baseBackgroundColor = palette.option
                config.baseForegroundColor = palette.muted
                config.background.strokeColor = palette.line
                config.background.strokeWidth = 1
            }
        case .filter:
            config.cornerStyle = .capsule
            ControlColors.styleFilter(&config, selected: isSelected)
        }
        var title = AttributedString(titleText)
        title.font = .systemFont(ofSize: fontSize, weight: isSelected ? .heavy : .bold)
        config.attributedTitle = title
        configuration = config
        accessibilityTraits = isSelected ? [.button, .selected] : .button
    }
}

/// 사진 위를 어둡게 덮는 그라데이션. 코드에서는 색을 정해 만들고, 스토리보드에서는 아래 하위 클래스를 쓴다.
class ScrimView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }

    init(colors: [UIColor], locations: [NSNumber]) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        configure(colors: colors, locations: locations)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    func configure(colors: [UIColor], locations: [NSNumber]) {
        isUserInteractionEnabled = false
        let gradient = layer as! CAGradientLayer
        gradient.colors = colors.map(\.cgColor)
        gradient.locations = locations
    }
}

/// 화면 위쪽을 어둡게 해서 머리글 글자를 읽기 쉽게 한다.
final class TopScrimView: ScrimView {
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure(colors: [UIColor(hex: 0x0A1018, alpha: 0.55), UIColor(hex: 0x0A1018, alpha: 0)], locations: [0, 1])
    }
}

/// 화면 아래쪽을 어둡게 해서 사진 위 글자를 읽기 쉽게 한다.
final class BottomScrimView: ScrimView {
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure(colors: [UIColor(hex: 0x0A1018, alpha: 0), UIColor(hex: 0x0A1018, alpha: 0.78)], locations: [0, 1])
    }
}

/// 장소 목록과 상세, 코스 시트에서 사용하는 공통 동작 버튼.
extension JejuUI {
    static func actionStyle(_ title: String, primary: Bool, symbol: String? = nil, size: CGFloat = 14) -> UIButton.Configuration {
        var config = UIButton.Configuration.filled()
        config.cornerStyle = .fixed
        config.background.cornerRadius = 14
        config.baseBackgroundColor = primary ? PagePalette.cream.cta : PagePalette.adaptive.card
        config.baseForegroundColor = primary ? .white : PagePalette.adaptive.ink
        if !primary {
            config.background.strokeWidth = 1
            config.background.strokeColor = PagePalette.adaptive.line
        }
        var text = AttributedString(title)
        text.font = .systemFont(ofSize: size, weight: .heavy)
        config.attributedTitle = text
        config.image = symbol.flatMap { UIImage(systemName: $0, withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: .bold)) }
        config.imagePlacement = .trailing
        config.imagePadding = 5
        config.contentInsets = .init(top: 0, leading: 4, bottom: 0, trailing: 4)
        return config
    }

    static func detailButton(_ title: String, action: @escaping () -> Void) -> UIButton {
        let button = placeButton(title, primary: false, action: action)
        button.configuration?.baseForegroundColor = PagePalette.adaptive.accent
        button.configuration?.background.strokeColor = PagePalette.adaptive.accent
        return button
    }

    static func courseButton(added: Bool = false, canToggle: Bool = true, action: @escaping () -> Void) -> UIButton {
        let title = added ? (canToggle ? "코스에서 빼기" : "추가됨") : "코스에 담기"
        let button = placeButton(title, primary: true, symbol: added ? nil : "plus", action: action)
        button.isEnabled = canToggle
        return button
    }

    static func stylePlaceButton(_ button: UIButton, title: String, primary: Bool, symbol: String? = nil) {
        button.configuration = actionStyle(title, primary: primary, symbol: symbol)
        button.titleLabel?.numberOfLines = 1
        button.titleLabel?.adjustsFontSizeToFitWidth = true
        button.titleLabel?.minimumScaleFactor = 0.78
    }

    static func placeButton(_ title: String, primary: Bool, symbol: String? = nil, action: @escaping () -> Void) -> UIButton {
        let button = UIButton(type: .system)
        stylePlaceButton(button, title: title, primary: primary, symbol: symbol)
        button.heightAnchor.constraint(equalToConstant: 48).isActive = true
        button.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return button
    }
}

/// 상세 본문을 다시 그려도 하단 버튼의 위치와 스크롤 여백은 유지한다.
final class PlaceActionBar: UIView {
    @IBOutlet private weak var buttons: UIStackView!

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    init(in host: UIViewController, scroll: UIScrollView) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = PagePalette.adaptive.background
        host.view.addSubview(self)
        let stack = JejuUI.stack(.horizontal, spacing: 8)
        addSubview(stack)
        buttons = stack
        let safe = host.view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            leadingAnchor.constraint(equalTo: host.view.leadingAnchor),
            trailingAnchor.constraint(equalTo: host.view.trailingAnchor),
            bottomAnchor.constraint(equalTo: host.view.bottomAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            stack.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -10),
            stack.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
        ])
        scroll.contentInset.bottom += 68
        scroll.verticalScrollIndicatorInsets.bottom += 68
    }

    func update(id: String, added: Bool, canToggle: Bool = true, course: @escaping () -> Void,
                favoriteChanged: @escaping () -> Void = {}) {
        buttons.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let add = JejuUI.courseButton(added: added, canToggle: canToggle, action: course)
        let liked = JourneyStore.shared.ids(.favorite).contains(id)
        let like = JejuUI.placeButton("저장", primary: false, symbol: liked ? "heart.fill" : "heart") {
            JourneyStore.shared.toggle(.favorite, id: id)
            favoriteChanged()
        }
        if liked {
            like.configuration?.baseForegroundColor = UIColor(light: UIColor(hex: 0xB43C35), dark: UIColor(hex: 0xFF958D))
            like.accessibilityTraits.insert(.selected)
        }
        like.accessibilityLabel = liked ? "저장 취소" : "저장"
        buttons.distribution = .fillEqually
        [add, like].forEach(buttons.addArrangedSubview)
    }
}
