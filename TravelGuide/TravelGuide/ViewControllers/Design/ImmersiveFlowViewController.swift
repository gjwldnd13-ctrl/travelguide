import UIKit

/// 전체 화면 사진·지도 위에 머리글과 바텀 시트를 올리는 화면의 공통 뼈대.
/// 발견(로컬 무드), 날씨 지도, 코스 화면이 이 클래스를 상속한다.
class ImmersiveFlowViewController: ViewController {
    // MARK: 하위 클래스가 정하는 값

    var palette: FlowPalette { .warm }
    /// 머리글 오른쪽 버튼의 (SF Symbol 이름, 접근성 설명). `nil`이면 숨긴다.
    var trailingButtonSpec: (symbol: String, label: String)? { nil }
    var primaryTitle: String { "" }
    var primarySymbol: String? { "arrow.right" }

    func buildSheetContent() -> [UIView] { [] }
    func primaryTapped() {}
    func trailingTapped() {}

    // MARK: 화면 요소

    let backgroundContainer = UIView()
    let backgroundImageView = UIImageView()
    let headerRow = UIStackView()
    let backButton = JejuUI.circleButton(symbol: "chevron.left", label: "뒤로")
    let trailingButton = JejuUI.circleButton(symbol: "arrow.right", label: "")
    let eyebrowLabel = JejuUI.label(size: 14, weight: .bold, color: .white.withAlphaComponent(0.92))
    let titleLabel = JejuUI.label(size: 32, weight: .heavy, color: .white, lines: 3)
    let titleStack = JejuUI.stack(.vertical, spacing: 6)
    private(set) lazy var sheet = FlowSheetView(palette: palette)

    private var sheetHeight: NSLayoutConstraint!
    private var sheetTop: NSLayoutConstraint!
    private(set) var isSheetExpanded = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(hex: 0x101820)
        buildBackground()
        buildHeader()
        buildSheet()
        reloadSheet()
    }

    // MARK: 구성

    private func buildBackground() {
        backgroundContainer.translatesAutoresizingMaskIntoConstraints = false
        backgroundContainer.clipsToBounds = true
        backgroundImageView.contentMode = .scaleAspectFill
        backgroundImageView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(backgroundContainer)
        backgroundContainer.addSubview(backgroundImageView)

        let top = ScrimView(colors: [UIColor(hex: 0x0A1018, alpha: 0.55), UIColor(hex: 0x0A1018, alpha: 0)],
                            locations: [0, 1])
        let bottom = ScrimView(colors: [UIColor(hex: 0x0A1018, alpha: 0), UIColor(hex: 0x0A1018, alpha: 0.78)],
                               locations: [0, 1])
        backgroundContainer.addSubview(top)
        backgroundContainer.addSubview(bottom)

        NSLayoutConstraint.activate([
            backgroundContainer.topAnchor.constraint(equalTo: view.topAnchor),
            backgroundContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            backgroundContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backgroundContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backgroundImageView.topAnchor.constraint(equalTo: backgroundContainer.topAnchor),
            backgroundImageView.bottomAnchor.constraint(equalTo: backgroundContainer.bottomAnchor),
            backgroundImageView.leadingAnchor.constraint(equalTo: backgroundContainer.leadingAnchor),
            backgroundImageView.trailingAnchor.constraint(equalTo: backgroundContainer.trailingAnchor),
            top.topAnchor.constraint(equalTo: backgroundContainer.topAnchor),
            top.leadingAnchor.constraint(equalTo: backgroundContainer.leadingAnchor),
            top.trailingAnchor.constraint(equalTo: backgroundContainer.trailingAnchor),
            top.heightAnchor.constraint(equalToConstant: 260),
            bottom.bottomAnchor.constraint(equalTo: backgroundContainer.bottomAnchor),
            bottom.leadingAnchor.constraint(equalTo: backgroundContainer.leadingAnchor),
            bottom.trailingAnchor.constraint(equalTo: backgroundContainer.trailingAnchor),
            bottom.heightAnchor.constraint(equalToConstant: 360),
        ])
    }

    private func buildHeader() {
        backButton.addAction(UIAction { [weak self] _ in self?.goBack() }, for: .touchUpInside)

        let spacer = UIView()
        let trailingSlot = UIView()
        trailingSlot.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([trailingSlot.widthAnchor.constraint(equalToConstant: 44),
                                     trailingSlot.heightAnchor.constraint(equalToConstant: 44)])
        if let spec = trailingButtonSpec {
            var config = trailingButton.configuration
            config?.image = UIImage(systemName: spec.symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .bold))
            trailingButton.configuration = config
            trailingButton.accessibilityLabel = spec.label
            trailingButton.addAction(UIAction { [weak self] _ in self?.trailingTapped() }, for: .touchUpInside)
            trailingSlot.addSubview(trailingButton)
            NSLayoutConstraint.activate([trailingButton.centerXAnchor.constraint(equalTo: trailingSlot.centerXAnchor),
                                         trailingButton.centerYAnchor.constraint(equalTo: trailingSlot.centerYAnchor)])
        }

        let brand = JejuUI.brandView()
        let brandWrap = UIView()
        brandWrap.translatesAutoresizingMaskIntoConstraints = false
        brandWrap.addSubview(brand)
        NSLayoutConstraint.activate([brand.centerXAnchor.constraint(equalTo: brandWrap.centerXAnchor),
                                     brand.centerYAnchor.constraint(equalTo: brandWrap.centerYAnchor)])
        _ = spacer

        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.translatesAutoresizingMaskIntoConstraints = false
        headerRow.addArrangedSubview(backButton)
        headerRow.addArrangedSubview(brandWrap)
        headerRow.addArrangedSubview(trailingSlot)
        view.addSubview(headerRow)

        titleStack.addArrangedSubview(eyebrowLabel)
        titleStack.addArrangedSubview(titleLabel)
        view.addSubview(titleStack)

        let guide = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            headerRow.topAnchor.constraint(equalTo: guide.topAnchor, constant: 8),
            headerRow.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            headerRow.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            headerRow.heightAnchor.constraint(equalToConstant: 44),
            titleStack.topAnchor.constraint(equalTo: headerRow.bottomAnchor, constant: 14),
            titleStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 22),
            titleStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -22),
        ])
    }

    private func buildSheet() {
        sheet.onToggle = { [weak self] in self?.toggleSheet() }
        sheet.onPrimary = { [weak self] in self?.primaryTapped() }
        sheet.setPrimary(title: primaryTitle, symbol: primarySymbol)
        view.addSubview(sheet)

        let guide = view.safeAreaLayoutGuide
        sheetHeight = sheet.heightAnchor.constraint(equalToConstant: 112)
        sheetTop = sheet.topAnchor.constraint(equalTo: guide.topAnchor, constant: 64)
        NSLayoutConstraint.activate([
            sheet.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            sheet.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            sheet.bottomAnchor.constraint(equalTo: guide.bottomAnchor),
            sheetHeight,
        ])
    }

    /// 시트 내용을 다시 만든다. 선택 상태가 바뀔 때 호출한다.
    func reloadSheet() {
        sheet.content.arrangedSubviews.forEach { $0.removeFromSuperview() }
        buildSheetContent().forEach { sheet.content.addArrangedSubview($0) }
        sheet.setPrimary(title: primaryTitle, symbol: primarySymbol)
    }

    func toggleSheet() { setSheetExpanded(!isSheetExpanded, animated: true) }

    func setSheetExpanded(_ expanded: Bool, animated: Bool) {
        isSheetExpanded = expanded
        sheetHeight.isActive = !expanded
        sheetTop.isActive = expanded
        sheet.setExpanded(expanded)
        sheetStateChanged(expanded)
        let changes = { self.view.layoutIfNeeded() }
        if animated {
            UIView.animate(withDuration: 0.35, delay: 0, usingSpringWithDamping: 0.92, initialSpringVelocity: 0,
                           options: [.allowUserInteraction], animations: changes)
        } else {
            changes()
        }
    }

    /// 시트가 펼쳐지거나 접힐 때 화면 위 요소를 정리한다.
    func sheetStateChanged(_ expanded: Bool) {
        titleStack.alpha = expanded ? 0 : 1
    }

    // MARK: 이동

    func goBack() {
        if let navigation = navigationController, navigation.viewControllers.count > 1 {
            navigation.popViewController(animated: true)
        } else if let presenter = navigationController?.presentingViewController ?? presentingViewController {
            _ = presenter
            (navigationController ?? self).dismiss(animated: true)
        } else {
            tabBarController?.selectedIndex = 0
        }
    }

    /// 스토리보드에 연결해 둔 이동(segue)을 실행한다.
    func go(_ segueIdentifier: String) {
        performSegue(withIdentifier: segueIdentifier, sender: self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if navigationController?.topViewController !== self {
            navigationController?.setNavigationBarHidden(false, animated: animated)
        }
    }

    // MARK: 시트 안에서 쓰는 부품

    func sectionTitle(_ text: String, linkTitle: String? = nil, link: (() -> Void)? = nil, hint: String? = nil) -> UIView {
        let title = JejuUI.label(text, size: 20, weight: .heavy, color: palette.ink)
        title.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let row = JejuUI.stack(.horizontal, spacing: 8, [title])
        row.alignment = .center
        if let hint {
            row.addArrangedSubview(UIView())
            let pill = PaddedLabel(text: hint, size: 11, weight: .heavy, color: UIColor(hex: 0x8F3C14), background: UIColor(hex: 0xFFEBDD))
            row.addArrangedSubview(pill)
        }
        if let linkTitle, let link {
            var config = UIButton.Configuration.plain()
            var text = AttributedString(linkTitle)
            text.font = .systemFont(ofSize: 14, weight: .heavy)
            config.attributedTitle = text
            config.baseForegroundColor = palette.accent == UIColor(hex: 0xA9D4FF) ? UIColor(hex: 0x2E6FD0) : palette.accent
            config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 0)
            let button = UIButton(configuration: config)
            button.addAction(UIAction { _ in link() }, for: .touchUpInside)
            button.setContentHuggingPriority(.required, for: .horizontal)
            row.addArrangedSubview(UIView())
            row.addArrangedSubview(button)
        }
        return row
    }

    /// 사진 위에 이름·부제를 얹은 장소 카드. 탭하면 `onTap`을 호출한다.
    func spotCard(_ place: JejuPlace, detail: String, onTap: @escaping () -> Void) -> UIView {
        let card = UIControl()
        card.backgroundColor = palette.card
        card.layer.cornerRadius = 14
        card.layer.borderWidth = 1
        card.layer.borderColor = palette.line.cgColor
        card.clipsToBounds = true
        card.accessibilityLabel = "\(place.name), \(detail)"

        let image = UIImageView(image: place.image)
        image.contentMode = .scaleAspectFill
        image.clipsToBounds = true
        image.translatesAutoresizingMaskIntoConstraints = false
        image.isUserInteractionEnabled = false
        let name = JejuUI.label(place.name, size: 14, weight: .heavy, color: palette.ink)
        let sub = JejuUI.label(detail, size: 12, color: palette.muted)
        let text = JejuUI.stack(.vertical, spacing: 2, [name, sub])
        text.isUserInteractionEnabled = false
        card.addSubview(image)
        card.addSubview(text)
        NSLayoutConstraint.activate([
            image.topAnchor.constraint(equalTo: card.topAnchor),
            image.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            image.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            image.heightAnchor.constraint(equalToConstant: 112),
            text.topAnchor.constraint(equalTo: image.bottomAnchor, constant: 8),
            text.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 10),
            text.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -10),
            text.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10),
        ])
        card.addAction(UIAction { _ in onTap() }, for: .touchUpInside)
        return card
    }
}

/// 안쪽 여백이 있는 둥근 알약 라벨. 글자 크기만큼만 자리를 차지한다.
final class PaddedLabel: UIView {
    private let label: UILabel
    private let insets = UIEdgeInsets(top: 4, left: 9, bottom: 4, right: 9)

    init(text: String, size: CGFloat, weight: UIFont.Weight, color: UIColor, background: UIColor) {
        label = JejuUI.label(text, size: size, weight: weight, color: color)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = background
        layer.cornerRadius = 11
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: topAnchor, constant: insets.top),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -insets.bottom),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: insets.left),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -insets.right),
        ])
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var intrinsicContentSize: CGSize {
        let size = label.intrinsicContentSize
        return CGSize(width: size.width + insets.left + insets.right, height: size.height + insets.top + insets.bottom)
    }
}
