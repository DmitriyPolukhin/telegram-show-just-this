import UIKit

/// A stand-in for Telegram's chat: just enough to open the viewer from.
final class ChatViewController: UIViewController {
    private let wallpaper = CAGradientLayer()
    private let scroll = UIScrollView()
    private let messages = UIStackView()
    private var tiles: [Int: PhotoTile] = [:]

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .light
        wallpaper.colors = [UIColor(red: 0.84, green: 0.89, blue: 0.6, alpha: 1), UIColor(red: 0.58, green: 0.79, blue: 0.55, alpha: 1), UIColor(red: 0.44, green: 0.71, blue: 0.59, alpha: 1)].map(\.cgColor)
        wallpaper.startPoint = CGPoint(x: 0.7, y: 0)
        wallpaper.endPoint = CGPoint(x: 0.3, y: 1)
        view.layer.addSublayer(wallpaper)

        messages.axis = .vertical
        messages.spacing = 6
        messages.alignment = .fill
        scroll.showsVerticalScrollIndicator = false
        scroll.contentInsetAdjustmentBehavior = .always
        scroll.addSubview(messages)
        view.addSubview(scroll)

        let photos = Photo.demo
        add(bubble(String(localized: "chat.first")), outgoing: false)
        add(tile(photos, 0, size: CGSize(width: 176, height: 214), time: "14:20"), outgoing: false)
        let album = UIStackView(arrangedSubviews: [tile(photos, 1, size: CGSize(width: 139, height: 132)), tile(photos, 2, size: CGSize(width: 139, height: 132), time: "14:22")])
        album.spacing = 2
        album.layer.cornerRadius = 18
        album.clipsToBounds = true
        add(album, outgoing: false)
        add(captioned(tile(photos, 3, size: CGSize(width: 280, height: 150)), text: photos[3].caption!, time: "14:31"), outgoing: true)

        let back = glass(content: symbol("chevron.left"), width: 44)
        let title = UILabel()
        title.numberOfLines = 2
        title.textAlignment = .center
        let text = NSMutableAttributedString(string: String(localized: "chat.friend"), attributes: [.font: UIFont.systemFont(ofSize: 16, weight: .semibold)])
        text.append(NSAttributedString(string: "\n" + String(localized: "chat.status"), attributes: [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: UIColor.secondaryLabel]))
        title.attributedText = text
        let name = glass(content: title, inset: 20)
        let avatar = UILabel()
        avatar.text = String(String(localized: "chat.friend").prefix(1))
        avatar.textAlignment = .center
        avatar.textColor = .white
        avatar.font = .systemFont(ofSize: 18, weight: .semibold)
        avatar.backgroundColor = UIColor(red: 0.18, green: 0.56, blue: 0.42, alpha: 1)
        avatar.layer.cornerRadius = 22
        avatar.clipsToBounds = true
        let input = UILabel()
        input.text = String(localized: "chat.input")
        input.textColor = .secondaryLabel
        input.font = .systemFont(ofSize: 16)
        let field = glass(content: input, inset: 16)
        [back, avatar, field].forEach { $0.isAccessibilityElement = false; $0.accessibilityElementsHidden = true }

        [scroll, messages, back, name, avatar, field].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }
        [back, name, avatar, field].forEach(view.addSubview)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            back.topAnchor.constraint(equalTo: safe.topAnchor, constant: 4), back.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            name.centerXAnchor.constraint(equalTo: view.centerXAnchor), name.topAnchor.constraint(equalTo: back.topAnchor), name.heightAnchor.constraint(equalToConstant: 44),
            avatar.topAnchor.constraint(equalTo: back.topAnchor), avatar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            avatar.widthAnchor.constraint(equalToConstant: 44), avatar.heightAnchor.constraint(equalToConstant: 44),
            field.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16), field.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            field.heightAnchor.constraint(equalToConstant: 44), field.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
            scroll.topAnchor.constraint(equalTo: view.topAnchor), scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor), scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            messages.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 60), messages.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -60),
            messages.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 10), messages.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -10),
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        wallpaper.frame = view.bounds
    }

    private func open(_ index: Int) {
        let viewer = PhotoViewerController(photos: Photo.demo, index: index, lock: nil)
        viewer.modalPresentationStyle = .fullScreen
        viewer.onClose = { [weak viewer] in viewer?.dismiss(animated: true) }
        let options = UIViewController.Transition.ZoomOptions()
        // The same question for every way out: the system's swipe asks it too.
        options.interactiveDismissShouldBegin = { [weak viewer] context in context.willBegin && viewer?.canClose == true }
        viewer.preferredTransition = .zoom(options: options) { [weak self, weak viewer] _ in viewer.flatMap { self?.tiles[$0.index] } }
        present(viewer, animated: true)
    }

    // MARK: Pieces

    private func add(_ content: UIView, outgoing: Bool) {
        let row = UIStackView(arrangedSubviews: outgoing ? [UIView(), content] : [content, UIView()])
        messages.addArrangedSubview(row)
    }

    private func tile(_ photos: [Photo], _ index: Int, size: CGSize, time: String? = nil) -> PhotoTile {
        let tile = PhotoTile(photo: photos[index], size: size, time: time)
        tile.addAction(UIAction { [weak self] _ in self?.open(index) }, for: .touchUpInside)
        tiles[index] = tile
        return tile
    }

    private func bubble(_ text: String) -> UIView {
        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: 16)
        label.numberOfLines = 0
        let bubble = UIView()
        bubble.backgroundColor = .white
        bubble.layer.cornerRadius = 18
        pin(label, in: bubble, insets: NSDirectionalEdgeInsets(top: 8, leading: 13, bottom: 8, trailing: 13))
        return bubble
    }

    private func captioned(_ tile: PhotoTile, text: String, time: String) -> UIView {
        tile.layer.cornerRadius = 0
        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: 16)
        label.numberOfLines = 0
        let clock = UILabel()
        clock.text = time
        clock.font = .systemFont(ofSize: 11)
        clock.textColor = UIColor(red: 0.24, green: 0.48, blue: 0.2, alpha: 1)
        clock.setContentCompressionResistancePriority(.required, for: .horizontal)
        clock.setContentHuggingPriority(.required, for: .horizontal)
        let line = UIStackView(arrangedSubviews: [label, clock])
        line.alignment = .lastBaseline
        line.spacing = 8
        line.isLayoutMarginsRelativeArrangement = true
        line.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 7, leading: 13, bottom: 9, trailing: 11)
        let stack = UIStackView(arrangedSubviews: [tile, line])
        stack.axis = .vertical
        stack.backgroundColor = UIColor(red: 0.89, green: 0.98, blue: 0.79, alpha: 1)
        stack.layer.cornerRadius = 18
        stack.clipsToBounds = true
        return stack
    }

    private func symbol(_ name: String) -> UIView {
        let view = UIImageView(image: UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .medium)))
        view.tintColor = .label
        view.contentMode = .center
        return view
    }

    private func glass(content: UIView, width: CGFloat? = nil, inset: CGFloat = 0) -> UIView {
        let glass = UIVisualEffectView(effect: UIGlassEffect(style: .regular))
        glass.cornerConfiguration = .capsule()
        pin(content, in: glass.contentView, insets: NSDirectionalEdgeInsets(top: 0, leading: inset, bottom: 0, trailing: inset))
        if let width {
            glass.widthAnchor.constraint(equalToConstant: width).isActive = true
            glass.heightAnchor.constraint(equalToConstant: 44).isActive = true
        }
        return glass
    }
}

func pin(_ view: UIView, in parent: UIView, insets: NSDirectionalEdgeInsets = .zero) {
    view.translatesAutoresizingMaskIntoConstraints = false
    parent.addSubview(view)
    NSLayoutConstraint.activate([
        view.topAnchor.constraint(equalTo: parent.topAnchor, constant: insets.top), view.bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -insets.bottom),
        view.leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: insets.leading), view.trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -insets.trailing),
    ])
}

final class PhotoTile: UIControl {
    init(photo: Photo, size: CGSize, time: String?) {
        super.init(frame: .zero)
        let image = UIImageView(image: photo.image)
        image.contentMode = .scaleAspectFill
        layer.cornerRadius = photo.album == nil ? 18 : 0
        clipsToBounds = true
        pin(image, in: self)
        widthAnchor.constraint(equalToConstant: size.width).isActive = true
        heightAnchor.constraint(equalToConstant: size.height).isActive = true
        if let time {
            let label = UILabel()
            label.text = "  \(time)  "
            label.font = .systemFont(ofSize: 11)
            label.textColor = .white
            label.backgroundColor = UIColor.black.withAlphaComponent(0.5)
            label.layer.cornerRadius = 9
            label.clipsToBounds = true
            label.translatesAutoresizingMaskIntoConstraints = false
            addSubview(label)
            NSLayoutConstraint.activate([
                label.heightAnchor.constraint(equalToConstant: 18),
                label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8), label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            ])
        }
        isAccessibilityElement = true
        accessibilityLabel = photo.description
        accessibilityTraits = [.image, .button]
        accessibilityIdentifier = "tile.\(photo.id)"
    }

    required init?(coder: NSCoder) { fatalError() }
}
