import UIKit

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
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
    /// 시트 안 하단 탭 바에서 현재 탭을 칠하는 색.
    var selected: UIColor = UIColor(hex: 0xFAE0CE)

    static let warm = FlowPalette(
        sheet: UIColor(hex: 0xFFFAF0), ink: UIColor(hex: 0x231F2B), muted: UIColor(hex: 0x6E626B),
        line: UIColor(hex: 0xE5D9C8), option: UIColor(hex: 0xF2EBE3), card: UIColor(hex: 0xFCF7F0),
        accent: UIColor(hex: 0x3049D8), accentText: .white,
        cta: UIColor(hex: 0xB84A14), ctaText: .white, hero: UIColor(hex: 0x26296C))

    static let cool = FlowPalette(
        sheet: UIColor(hex: 0xEEF3FC), ink: UIColor(hex: 0x18293F), muted: UIColor(hex: 0x4E6079),
        line: UIColor(hex: 0xC5D3E8), option: UIColor(hex: 0xDCE6F5), card: UIColor(hex: 0xF7FAFF),
        accent: UIColor(hex: 0xA9D4FF), accentText: UIColor(hex: 0x18293F),
        cta: UIColor(hex: 0xA9D4FF), ctaText: UIColor(hex: 0x18293F), hero: UIColor(hex: 0x1F3A68), selected: UIColor(hex: 0xCEE5FC))
}

enum JejuUI {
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

    static func brandView(textColor: UIColor = .white) -> UIView {
        let mark = UIView()
        mark.backgroundColor = UIColor(hex: 0xF29A55)
        mark.layer.cornerRadius = 7
        mark.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([mark.widthAnchor.constraint(equalToConstant: 24),
                                     mark.heightAnchor.constraint(equalToConstant: 24)])
        let name = label("제주사이", size: 16, weight: .heavy, color: textColor)
        let row = stack(.horizontal, spacing: 8, [mark, name])
        row.alignment = .center
        row.isAccessibilityElement = true
        row.accessibilityLabel = "제주사이"
        return row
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
    private let palette: FlowPalette
    private let titleText: String

    init(title: String, palette: FlowPalette, height: CGFloat = 42) {
        self.palette = palette
        self.titleText = title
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
        config.cornerStyle = .medium
        config.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8)
        config.titleAlignment = .center
        config.baseBackgroundColor = isSelected ? palette.accent : palette.option
        config.baseForegroundColor = isSelected ? palette.accentText : palette.ink
        config.background.strokeColor = isSelected ? palette.accent : palette.line
        config.background.strokeWidth = 1
        var title = AttributedString(titleText)
        title.font = .systemFont(ofSize: 14, weight: isSelected ? .heavy : .bold)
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
