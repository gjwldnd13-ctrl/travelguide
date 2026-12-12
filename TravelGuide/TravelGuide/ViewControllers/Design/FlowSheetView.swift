import UIKit

/// 사진·지도 위로 올라오는 바텀 시트. 접으면 손잡이와 주요 버튼만 보이고, 펼치면 옵션 목록이 보인다.
final class FlowSheetView: UIView {
    let palette: FlowPalette
    let handleButton = UIButton(type: .system)
    let scrollView = UIScrollView()
    let content = JejuUI.stack(.vertical, spacing: 18)
    let footerButton = UIButton(type: .system)

    var onToggle: (() -> Void)?
    var onPrimary: (() -> Void)?

    private let grabber = UIView()
    private var isExpanded = false

    init(palette: FlowPalette) {
        self.palette = palette
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = palette.sheet
        layer.cornerRadius = 28
        layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.18
        layer.shadowRadius = 14
        layer.shadowOffset = CGSize(width: 0, height: -3)
        build()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func build() {
        handleButton.translatesAutoresizingMaskIntoConstraints = false
        handleButton.accessibilityLabel = "옵션 펼치기"
        handleButton.addAction(UIAction { [weak self] _ in self?.onToggle?() }, for: .touchUpInside)
        grabber.backgroundColor = palette.muted.withAlphaComponent(0.4)
        grabber.layer.cornerRadius = 2
        grabber.isUserInteractionEnabled = false
        grabber.translatesAutoresizingMaskIntoConstraints = false
        handleButton.addSubview(grabber)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.alpha = 0
        scrollView.addSubview(content)

        var config = UIButton.Configuration.filled()
        config.baseBackgroundColor = palette.cta
        config.baseForegroundColor = palette.ctaText
        config.cornerStyle = .large
        config.imagePlacement = .trailing
        config.imagePadding = 8
        footerButton.configuration = config
        footerButton.translatesAutoresizingMaskIntoConstraints = false
        footerButton.addAction(UIAction { [weak self] _ in self?.onPrimary?() }, for: .touchUpInside)

        addSubview(scrollView)
        addSubview(handleButton)
        addSubview(footerButton)

        let swipe = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        handleButton.addGestureRecognizer(swipe)

        NSLayoutConstraint.activate([
            handleButton.topAnchor.constraint(equalTo: topAnchor),
            handleButton.leadingAnchor.constraint(equalTo: leadingAnchor),
            handleButton.trailingAnchor.constraint(equalTo: trailingAnchor),
            handleButton.heightAnchor.constraint(equalToConstant: 30),
            grabber.centerXAnchor.constraint(equalTo: handleButton.centerXAnchor),
            grabber.centerYAnchor.constraint(equalTo: handleButton.centerYAnchor),
            grabber.widthAnchor.constraint(equalToConstant: 38),
            grabber.heightAnchor.constraint(equalToConstant: 4),

            footerButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            footerButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            footerButton.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            footerButton.heightAnchor.constraint(equalToConstant: 56),

            scrollView.topAnchor.constraint(equalTo: handleButton.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: footerButton.topAnchor, constant: -10),

            content.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 4),
            content.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 20),
            content.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -20),
            content.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -16),
            content.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -40),
        ])
    }

    func setPrimary(title: String, symbol: String?) {
        var config = footerButton.configuration ?? .filled()
        var text = AttributedString(title)
        text.font = .systemFont(ofSize: 17, weight: .heavy)
        config.attributedTitle = text
        config.image = symbol.flatMap { UIImage(systemName: $0, withConfiguration: UIImage.SymbolConfiguration(weight: .bold)) }
        footerButton.configuration = config
        footerButton.accessibilityLabel = title
    }

    func setExpanded(_ expanded: Bool) {
        isExpanded = expanded
        scrollView.alpha = expanded ? 1 : 0
        scrollView.isUserInteractionEnabled = expanded
        handleButton.accessibilityLabel = expanded ? "옵션 접기" : "옵션 펼치기"
        if !expanded { scrollView.setContentOffset(.zero, animated: false) }
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard gesture.state == .ended else { return }
        let dy = gesture.translation(in: self).y
        if (dy < -24 && !isExpanded) || (dy > 24 && isExpanded) { onToggle?() }
    }
}
