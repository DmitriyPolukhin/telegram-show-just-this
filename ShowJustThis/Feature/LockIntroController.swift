import UIKit

/// Shown once, before the first lock: how to get back, and what the lock does not cover.
final class LockIntroController: UIViewController {
    private let onLock: () -> Void
    private let stack = UIStackView()
    private static let top: CGFloat = 32
    /// Smaller than the top: the last button has no background, and its own padding is already air.
    private static let bottom: CGFloat = 16

    init(onLock: @escaping () -> Void) {
        self.onLock = onLock
        super.init(nibName: nil, bundle: nil)
        sheetPresentationController?.detents = [.custom { [weak self] context in
            guard let self else { return nil }
            let width = self.view.bounds.width - 48
            let content = self.stack.systemLayoutSizeFitting(CGSize(width: width, height: 0), withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel).height
            // The sheet adds the safe area below this height by itself. Counted twice, it left a hole under the last button.
            return min(Self.top + content + Self.bottom - self.view.safeAreaInsets.bottom, context.maximumDetentValue)
        }]
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        sheetPresentationController?.invalidateDetents()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        // Solid, not glass: this text has to be read over any photo.
        overrideUserInterfaceStyle = .dark
        // A subview, because the sheet replaces the background of its own view with glass.
        let fill = UIView()
        fill.backgroundColor = UIColor(white: 0.12, alpha: 1)
        pin(fill, in: view)
        let title = UILabel()
        title.text = String(localized: "intro.title")
        title.font = .preferredFont(forTextStyle: .title2).bold
        title.accessibilityTraits = .header
        let text = UILabel()
        text.text = String(localized: "intro.text")
        text.font = .preferredFont(forTextStyle: .body)
        text.textColor = UIColor(white: 0.82, alpha: 1)
        for label in [title, text] {
            label.numberOfLines = 0
            label.textAlignment = .center
            label.adjustsFontForContentSizeCategory = true
        }

        var primary = UIButton.Configuration.prominentGlass()
        primary.title = String(localized: "intro.lock")
        primary.buttonSize = .large
        var later = UIButton.Configuration.plain()
        later.title = String(localized: "intro.later")
        later.buttonSize = .large
        let lockButton = UIButton(configuration: primary, primaryAction: UIAction { [weak self] _ in
            guard let self else { return }
            let onLock = self.onLock
            self.dismiss(animated: true, completion: onLock)
        })
        lockButton.accessibilityIdentifier = "intro.lock"
        let laterButton = UIButton(configuration: later, primaryAction: UIAction { [weak self] _ in self?.dismiss(animated: true) })
        laterButton.accessibilityIdentifier = "intro.later"

        stack.axis = .vertical
        stack.spacing = 8
        [title, text, lockButton, laterButton].forEach(stack.addArrangedSubview)
        stack.setCustomSpacing(24, after: text)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.topAnchor, constant: Self.top),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
        ])
    }
}

private extension UIFont {
    var bold: UIFont { UIFont(descriptor: fontDescriptor.withSymbolicTraits(.traitBold) ?? fontDescriptor, size: 0) }
}
