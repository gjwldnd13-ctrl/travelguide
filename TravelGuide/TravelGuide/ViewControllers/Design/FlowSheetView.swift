import UIKit

/// 사진·지도 위로 올라오는 바텀 시트. 접으면 손잡이와 주요 버튼만 보이고, 펼치면 옵션 목록이 보인다.
/// 모양과 배치는 스토리보드에 있고, 이 클래스는 색 적용과 펼침 상태만 맡는다.
final class FlowSheetView: UIView {
    @IBOutlet weak var handleButton: UIButton!
    @IBOutlet weak var grabber: UIView!
    @IBOutlet weak var scrollView: UIScrollView!
    @IBOutlet weak var content: UIStackView!
    @IBOutlet weak var footerButton: UIButton!
    /// 하단 탭 바가 들어가는 자리. 펼쳤을 때만 높이가 생긴다.
    @IBOutlet weak var tabNav: UIView!
    @IBOutlet weak var tabNavHeight: NSLayoutConstraint!

    /// 시트 안 탭 바 높이(시안의 61pt).
    static let tabNavExpandedHeight: CGFloat = 61

    var onToggle: (() -> Void)?
    var onPrimary: (() -> Void)?

    private var isExpanded = false

    override func awakeFromNib() {
        super.awakeFromNib()
        layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.18
        layer.shadowRadius = 14
        layer.shadowOffset = CGSize(width: 0, height: -3)
        scrollView.alpha = 0
        scrollView.isUserInteractionEnabled = false

        handleButton.addAction(UIAction { [weak self] _ in self?.onToggle?() }, for: .touchUpInside)
        footerButton.addAction(UIAction { [weak self] _ in self?.onPrimary?() }, for: .touchUpInside)
        handleButton.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:))))
    }

    /// 화면 종류(로컬 무드, 날씨)에 맞는 색을 입힌다.
    func apply(_ palette: FlowPalette) {
        backgroundColor = palette.sheet
        grabber.backgroundColor = palette.muted.withAlphaComponent(0.4)
        var config = footerButton.configuration ?? .filled()
        config.baseBackgroundColor = palette.cta
        config.baseForegroundColor = palette.ctaText
        footerButton.configuration = config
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

    func setExpanded(_ expanded: Bool, showsTabBar: Bool) {
        isExpanded = expanded
        tabNavHeight.constant = expanded && showsTabBar ? Self.tabNavExpandedHeight : 0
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
