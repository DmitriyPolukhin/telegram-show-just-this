import UIKit

/// One button in one place: open before, closed after. For a moment it says what is visible.
final class LockButton: UIControl {
    var menuProvider: (() -> UIMenu?)?

    private let glass = UIVisualEffectView(effect: UIGlassEffect(style: .regular))
    private let icon = UIView()
    private let closedIcon = UIImageView(image: UIImage(systemName: "lock.fill"))
    private let openIcon = UIImageView(image: UIImage(systemName: "lock.open"))
    private let label = UILabel()
    private var iconOnly: NSLayoutConstraint!
    private var withLabel: NSLayoutConstraint!

    override init(frame: CGRect) {
        super.init(frame: frame)
        glass.isUserInteractionEnabled = false
        glass.cornerConfiguration = .capsule()
        for state in [closedIcon, openIcon] {
            state.preferredSymbolConfiguration = .init(pointSize: 18, weight: .medium)
            state.contentMode = .center
            state.tintColor = .white
            state.frame = icon.bounds
            state.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            icon.addSubview(state)
        }
        label.font = .systemFont(ofSize: 15, weight: .medium)
        label.textColor = .white
        label.alpha = 0

        addSubview(glass)
        glass.contentView.addSubview(label)
        glass.contentView.addSubview(icon)
        [glass, icon, label].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }
        iconOnly = widthAnchor.constraint(equalToConstant: 44)
        withLabel = label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 44), iconOnly,
            glass.topAnchor.constraint(equalTo: topAnchor), glass.bottomAnchor.constraint(equalTo: bottomAnchor),
            glass.leadingAnchor.constraint(equalTo: leadingAnchor), glass.trailingAnchor.constraint(equalTo: trailingAnchor),
            icon.trailingAnchor.constraint(equalTo: trailingAnchor), icon.widthAnchor.constraint(equalToConstant: 44),
            icon.topAnchor.constraint(equalTo: topAnchor), icon.bottomAnchor.constraint(equalTo: bottomAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.trailingAnchor.constraint(equalTo: icon.leadingAnchor, constant: 4),
        ])
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityIdentifier = "lock"
        isContextMenuInteractionEnabled = true
        setClosed(false, animated: false)
    }

    required init?(coder: NSCoder) { fatalError() }

    func setClosed(_ closed: Bool, animated: Bool) {
        let (new, old) = closed ? (closedIcon, openIcon) : (openIcon, closedIcon)
        // Two images and not a symbol effect: that one leaves the old symbol behind when the button moves.
        let small = UIAccessibility.isReduceMotionEnabled ? .identity : CGAffineTransform(scaleX: 0.5, y: 0.5)
        if animated {
            UIView.performWithoutAnimation { new.transform = small }
            UIView.animate(springDuration: 0.4, bounce: 0.3) { new.alpha = 1; new.transform = .identity }
            UIView.animate(withDuration: 0.14) { old.alpha = 0; old.transform = small }
        } else {
            new.alpha = 1; new.transform = .identity; old.alpha = 0
        }
        accessibilityLabel = String(localized: closed ? "lock.unlock" : "lock.action")
    }

    /// Call inside an animation block together with `superview.layoutIfNeeded()`.
    func setMessage(_ text: String?) {
        if let text { label.text = text }
        label.alpha = text == nil ? 0 : 1
        (text == nil ? withLabel : iconOnly)?.isActive = false
        (text == nil ? iconOnly : withLabel)?.isActive = true
    }

    override func contextMenuInteraction(_ interaction: UIContextMenuInteraction, configurationForMenuAtLocation location: CGPoint) -> UIContextMenuConfiguration? {
        guard let menu = menuProvider?() else { return nil }
        return UIContextMenuConfiguration(actionProvider: { _ in menu })
    }
}
