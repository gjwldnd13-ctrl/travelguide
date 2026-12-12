import UIKit

/// 사진 위가 아닌 일반 페이지(저장, 마이, 장소 목록 등)가 쓰는 색 모음.
struct PagePalette {
    let background: UIColor
    let card: UIColor
    let ink: UIColor
    let muted: UIColor
    let line: UIColor
    let accent: UIColor
    let highlight: UIColor
    let cta: UIColor

    static let cream = PagePalette(
        background: UIColor(hex: 0xF6F0E6), card: UIColor(hex: 0xFCF7F0), ink: UIColor(hex: 0x231F2B),
        muted: UIColor(hex: 0x6E626B), line: UIColor(hex: 0xE5D9C8), accent: UIColor(hex: 0x3049D8),
        highlight: UIColor(hex: 0xF2761E), cta: UIColor(hex: 0xB84A14))

    static let sky = PagePalette(
        background: UIColor(hex: 0xE9F4F7), card: UIColor(hex: 0xFFFDF5), ink: UIColor(hex: 0x17323B),
        muted: UIColor(hex: 0x4F6470), line: UIColor(hex: 0xBFD3D9), accent: UIColor(hex: 0x3049D8),
        highlight: UIColor(hex: 0xF2761E), cta: UIColor(hex: 0xB84A14))
}

/// 위에 머리글(뒤로 가기, 로고)이 있고 아래가 스크롤되는 일반 페이지의 뼈대.
class PageViewController: ViewController {
    var pagePalette: PagePalette { .cream }
    var showsBack: Bool { true }

    func buildContent() -> [UIView] { [] }

    let scrollView = UIScrollView()
    let content = JejuUI.stack(.vertical, spacing: 16)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = pagePalette.background
        buildHeader()
        buildScroll()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        reload()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if navigationController?.topViewController !== self {
            navigationController?.setNavigationBarHidden(false, animated: animated)
        }
    }

    private let headerRow = UIView()

    private func buildHeader() {
        headerRow.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(headerRow)

        let brand = JejuUI.brandView(textColor: pagePalette.ink)
        headerRow.addSubview(brand)
        NSLayoutConstraint.activate([
            headerRow.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            headerRow.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerRow.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            headerRow.heightAnchor.constraint(equalToConstant: 48),
            brand.centerXAnchor.constraint(equalTo: headerRow.centerXAnchor),
            brand.centerYAnchor.constraint(equalTo: headerRow.centerYAnchor),
        ])

        guard showsBack else { return }
        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: "chevron.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .bold))
        config.baseForegroundColor = pagePalette.ink
        let back = UIButton(configuration: config)
        back.translatesAutoresizingMaskIntoConstraints = false
        back.layer.cornerRadius = 22
        back.layer.borderWidth = 1
        back.layer.borderColor = pagePalette.line.cgColor
        back.backgroundColor = pagePalette.card.withAlphaComponent(0.7)
        back.accessibilityLabel = "이전 화면으로 돌아가기"
        back.addAction(UIAction { [weak self] _ in self?.goBack() }, for: .touchUpInside)
        headerRow.addSubview(back)
        NSLayoutConstraint.activate([
            back.leadingAnchor.constraint(equalTo: headerRow.leadingAnchor, constant: 20),
            back.centerYAnchor.constraint(equalTo: headerRow.centerYAnchor),
            back.widthAnchor.constraint(equalToConstant: 44),
            back.heightAnchor.constraint(equalToConstant: 44),
        ])
    }

    private func buildScroll() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        scrollView.keyboardDismissMode = .onDrag
        view.addSubview(scrollView)
        scrollView.addSubview(content)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: headerRow.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            content.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 12),
            content.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 20),
            content.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -20),
            content.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -32),
            content.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -40),
        ])
    }

    /// 내용을 다시 만든다.
    func reload() {
        content.arrangedSubviews.forEach { $0.removeFromSuperview() }
        buildContent().forEach { content.addArrangedSubview($0) }
    }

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

    func go(_ segueIdentifier: String) {
        performSegue(withIdentifier: segueIdentifier, sender: self)
    }

    // MARK: 부품

    func heading(_ text: String, size: CGFloat = 34) -> UILabel {
        JejuUI.label(text, size: size, weight: .heavy, color: pagePalette.ink, lines: 0)
    }

    func bodyText(_ text: String, size: CGFloat = 15) -> UILabel {
        JejuUI.label(text, size: size, color: pagePalette.muted, lines: 0)
    }

    func cardContainer(_ inner: UIView, padding: CGFloat = 16, radius: CGFloat = 18) -> UIView {
        let card = UIView()
        card.backgroundColor = pagePalette.card
        card.layer.cornerRadius = radius
        card.layer.borderWidth = 1
        card.layer.borderColor = pagePalette.line.cgColor
        inner.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(inner)
        NSLayoutConstraint.activate([
            inner.topAnchor.constraint(equalTo: card.topAnchor, constant: padding),
            inner.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -padding),
            inner.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: padding),
            inner.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -padding),
        ])
        return card
    }

    /// 채운 배경의 큰 버튼. `filled`가 `false`이면 테두리만 있는 버튼이다.
    func largeButton(_ title: String, filled: Bool, symbol: String? = "arrow.right", action: @escaping () -> Void) -> UIButton {
        var config = filled ? UIButton.Configuration.filled() : UIButton.Configuration.plain()
        config.cornerStyle = .large
        config.baseBackgroundColor = filled ? pagePalette.cta : .clear
        config.baseForegroundColor = filled ? .white : pagePalette.ink
        config.imagePlacement = .trailing
        config.imagePadding = 8
        config.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16)
        config.image = symbol.flatMap { UIImage(systemName: $0, withConfiguration: UIImage.SymbolConfiguration(weight: .bold)) }
        var text = AttributedString(title)
        text.font = .systemFont(ofSize: 16, weight: .heavy)
        config.attributedTitle = text
        let button = UIButton(configuration: config)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 52).isActive = true
        if !filled {
            button.layer.cornerRadius = 16
            button.layer.borderWidth = 1.5
            button.layer.borderColor = pagePalette.line.cgColor
        }
        button.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return button
    }
}
