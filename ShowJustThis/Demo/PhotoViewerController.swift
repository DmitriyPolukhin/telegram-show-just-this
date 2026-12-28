import UIKit

/// Telegram's photo viewer in miniature, with one addition: it can be locked to what is on screen.
final class PhotoViewerController: UIViewController, UIScrollViewDelegate, UIGestureRecognizerDelegate {
    var onClose: (() -> Void)?
    private(set) var index: Int

    private let photos: [Photo]
    private var lock: ViewerLock? { didSet { ViewerLockStore.current = lock } }
    private var controlsHidden: Bool
    private var hideMessage: DispatchWorkItem?
    private var isConfirming = false

    private let gap: CGFloat = 20
    private let pager = UIScrollView()
    private let pages: [PhotoPageView]
    private let lockButton = LockButton()
    private let backButton = UIButton(configuration: .glass())
    private let moreButton = UIButton(configuration: .glass())
    private let lockGlass = GlassGroup()
    private weak var drop: UIView?
    private let nameLabel = UILabel()
    private let dateLabel = UILabel()
    private let counterLabel = UILabel()
    private let counter = UIVisualEffectView(effect: UIGlassEffect(style: .regular))
    private var hideCounter: DispatchWorkItem?
    private let forwardButton = UIButton(configuration: .glass())
    private let drawButton = UIButton(configuration: .glass())
    private let deleteButton = UIButton(configuration: .glass())
    private let titleGlass = UIVisualEffectView(effect: UIGlassEffect(style: .regular))
    private let caption = UILabel()
    private let dots = UIPageControl()
    private lazy var ordinaryControls: [UIView] = [backButton, titleGlass, moreButton, caption, forwardButton, drawButton, deleteButton]
    private lazy var lockBesideMore = lockButton.trailingAnchor.constraint(equalTo: moreButton.leadingAnchor, constant: -8)
    private lazy var lockAtEdge = lockButton.trailingAnchor.constraint(equalTo: moreButton.trailingAnchor)
    private lazy var lockCentered = lockButton.centerXAnchor.constraint(equalTo: view.centerXAnchor)

    init(photos: [Photo], index: Int, lock: ViewerLock?) {
        self.photos = photos
        self.index = index
        self.lock = lock
        controlsHidden = lock != nil
        pages = photos.map(PhotoPageView.init)
        super.init(nibName: nil, bundle: nil)
        overrideUserInterfaceStyle = .dark
    }

    required init?(coder: NSCoder) { fatalError() }

    // MARK: What the lock changes

    /// Everything outside this range is not hidden but absent: there is nothing to peek at while the photo bounces.
    private var visible: ClosedRange<Int> {
        guard let lock else { return 0...photos.count - 1 }
        guard lock.scope == .album, let album = photos[index].album else { return index...index }
        let members = photos.indices.filter { photos[$0].album == album }
        return members.first!...members.last!
    }

    var canClose: Bool { lock == nil && !pages[index].isZoomed }

    /// Leaving the app under the lock takes a second swipe, so it does not happen by accident.
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { lock == nil ? [] : [.top, .bottom] }
    override var prefersStatusBarHidden: Bool { controlsHidden || lock != nil }
    override var preferredStatusBarUpdateAnimation: UIStatusBarAnimation { .fade }

    override func accessibilityPerformEscape() -> Bool {
        guard lock == nil else { return true }
        close()
        return true
    }

    private func close() {
        guard lock == nil else { return }
        onClose?()
    }

    // MARK: Locking

    private func askToLock(_ scope: ViewerLock.Scope) {
        guard OwnerAuth.isAvailable else {
            let alert = UIAlertController(title: String(localized: "passcode.title"), message: String(localized: "passcode.text"), preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: String(localized: "ok"), style: .default))
            return present(alert, animated: true)
        }
        if ViewerLockStore.introSeen { return apply(scope) }
        present(LockIntroController { [weak self] in
            ViewerLockStore.introSeen = true
            self?.apply(scope)
        }, animated: true)
    }

    private func apply(_ scope: ViewerLock.Scope) {
        lock = ViewerLock(photoID: photos[index].id, scope: scope)
        controlsHidden = false
        layoutPages()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        let message = String(localized: scope == .album ? "lock.done.album" : "lock.done.photo")
        updateControls(message: message)
        // The lock closes where it can be seen: in the message, not on the way to it.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            if self?.lock != nil { self?.lockButton.setClosed(true, animated: true) }
        }
        UIAccessibility.post(notification: .announcement, argument: message)
        let hide = DispatchWorkItem { [weak self] in
            guard let self, self.lock != nil else { return }
            // By ear a hidden lock cannot be found.
            self.controlsHidden = !UIAccessibility.isVoiceOverRunning
            self.updateControls()
        }
        hideMessage = hide
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: hide)
    }

    private func unlock() {
        guard !isConfirming else { return }
        isConfirming = true
        hideMessage?.cancel()
        updateControls()
        Task {
            let confirmed = await OwnerAuth.confirm()
            isConfirming = false
            guard confirmed else { return }
            lock = nil
            controlsHidden = false
            layoutPages()
            updateControls()
        }
    }

    // MARK: View

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        view.accessibilityViewIsModal = true
        pager.isPagingEnabled = true
        pager.alwaysBounceHorizontal = true
        pager.showsHorizontalScrollIndicator = false
        pager.contentInsetAdjustmentBehavior = .never
        pager.delegate = self
        pager.accessibilityIdentifier = "pager"
        view.addSubview(pager)

        let double = UITapGestureRecognizer(target: self, action: #selector(doubleTap))
        double.numberOfTapsRequired = 2
        let single = UITapGestureRecognizer(target: self, action: #selector(singleTap))
        single.require(toFail: double)
        let pull = UIPanGestureRecognizer(target: self, action: #selector(pullWhileLocked))
        pull.delegate = self
        [double, single, pull].forEach(pager.addGestureRecognizer)

        setUpControls()
        updateControls(animated: false)
    }

    private func setUpControls() {
        let symbols = UIImage.SymbolConfiguration(pointSize: 18, weight: .medium)
        for (button, symbol, key) in [
            (backButton, "chevron.left", "viewer.back"), (moreButton, "ellipsis", "viewer.more"),
            (forwardButton, "arrowshape.turn.up.right", "viewer.forward"), (drawButton, "pencil.tip.crop.circle", "viewer.draw"), (deleteButton, "trash", "viewer.delete"),
        ] {
            button.configuration?.image = UIImage(systemName: symbol, withConfiguration: symbols)
            button.configuration?.baseForegroundColor = .white
            button.configuration?.cornerStyle = .capsule
            button.accessibilityLabel = Bundle.main.localizedString(forKey: key, value: nil, table: nil)
            button.accessibilityIdentifier = key
        }
        backButton.addAction(UIAction { [weak self] _ in self?.close() }, for: .touchUpInside)
        moreButton.showsMenuAsPrimaryAction = true
        // The items and their order are Telegram's own (`contextMenuMainItems` in ChatImageGalleryItem.swift, 13.5).
        let toChat = { [weak self] (_: UIAction) in self?.close() ?? () }
        let elsewhere = { [weak self] (_: UIAction) in self?.showNote(String(localized: "viewer.notInDemo")) ?? () }
        moreButton.menu = UIMenu(children: [
            UIAction(title: String(localized: "viewer.showInChat"), image: UIImage(systemName: "text.bubble"), handler: toChat),
            UIAction(title: String(localized: "viewer.createSticker"), image: UIImage(systemName: "face.smiling"), handler: elsewhere),
            UIAction(title: String(localized: "viewer.saveImage"), image: UIImage(systemName: "arrow.down.to.line"), handler: elsewhere),
            UIAction(title: String(localized: "viewer.reply"), image: UIImage(systemName: "arrowshape.turn.up.left"), handler: toChat),
            UIAction(title: String(localized: "viewer.delete"), image: UIImage(systemName: "trash"), attributes: .destructive, handler: elsewhere),
        ])
        [forwardButton, drawButton, deleteButton].forEach { $0.addAction(UIAction(handler: elsewhere), for: .touchUpInside) }
        lockButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            if self.lock == nil { self.askToLock(.photo) } else { self.unlock() }
        }, for: .touchUpInside)
        lockButton.menuProvider = { [weak self] in
            guard let self, self.lock == nil, self.photos[self.index].album != nil else { return nil }
            return UIMenu(children: [
                UIAction(title: String(localized: "lock.scope.photo"), image: UIImage(systemName: "photo")) { [weak self] _ in self?.askToLock(.photo) },
                UIAction(title: String(localized: "lock.scope.album"), image: UIImage(systemName: "photo.stack")) { [weak self] _ in self?.askToLock(.album) },
            ])
        }

        // Sizes and fonts of the title and the counter are those of GalleryTitleView.swift, 13.5.
        nameLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        dateLabel.font = .systemFont(ofSize: 12)
        dateLabel.textColor = UIColor(white: 1, alpha: 0.5)
        nameLabel.textColor = .white
        let title = UIStackView(arrangedSubviews: [nameLabel, dateLabel])
        title.axis = .vertical
        title.alignment = .center
        titleGlass.cornerConfiguration = .capsule()
        titleGlass.isUserInteractionEnabled = false
        titleGlass.contentView.addSubview(title)
        title.translatesAutoresizingMaskIntoConstraints = false
        titleGlass.isAccessibilityElement = true
        titleGlass.accessibilityTraits = .header
        titleGlass.accessibilityIdentifier = "title"
        counterLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        counterLabel.textColor = .white
        counter.cornerConfiguration = .capsule()
        counter.isUserInteractionEnabled = false
        counter.alpha = 0
        counter.isAccessibilityElement = true
        counter.accessibilityIdentifier = "counter"
        pin(counterLabel, in: counter.contentView, insets: NSDirectionalEdgeInsets(top: 0, leading: 12, bottom: 0, trailing: 12))
        // Telegram's title is at least 178 pt wide. The lock takes some of that room, and the middle must stay the middle.
        let titleWidth = titleGlass.widthAnchor.constraint(equalToConstant: 178)
        titleWidth.priority = .defaultHigh
        caption.numberOfLines = 0
        caption.font = .systemFont(ofSize: 16)
        caption.textColor = .white
        caption.accessibilityIdentifier = "caption"
        dots.isUserInteractionEnabled = false
        dots.accessibilityIdentifier = "dots"

        let safe = view.safeAreaLayoutGuide
        for control in ordinaryControls + [counter, lockGlass, lockButton, dots] {
            control.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(control)
        }
        lockGlass.contentView.addSubview(lockButton)
        NSLayoutConstraint.activate([
            lockGlass.leadingAnchor.constraint(equalTo: view.leadingAnchor), lockGlass.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            lockGlass.topAnchor.constraint(equalTo: view.topAnchor), lockGlass.bottomAnchor.constraint(equalTo: backButton.bottomAnchor, constant: 16),
            backButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16), backButton.topAnchor.constraint(equalTo: safe.topAnchor, constant: 4),
            backButton.widthAnchor.constraint(equalToConstant: 44), backButton.heightAnchor.constraint(equalToConstant: 44),
            titleGlass.centerXAnchor.constraint(equalTo: view.centerXAnchor), titleGlass.topAnchor.constraint(equalTo: backButton.topAnchor), titleGlass.heightAnchor.constraint(equalToConstant: 44),
            titleWidth, titleGlass.trailingAnchor.constraint(lessThanOrEqualTo: moreButton.leadingAnchor, constant: -8 - 44 - 8),
            title.centerXAnchor.constraint(equalTo: titleGlass.centerXAnchor), title.centerYAnchor.constraint(equalTo: titleGlass.centerYAnchor),
            title.leadingAnchor.constraint(greaterThanOrEqualTo: titleGlass.leadingAnchor, constant: 14),
            counter.centerXAnchor.constraint(equalTo: view.centerXAnchor), counter.topAnchor.constraint(equalTo: titleGlass.bottomAnchor, constant: 8), counter.heightAnchor.constraint(equalToConstant: 24),
            forwardButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 26), drawButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            deleteButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -26),
            moreButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16), moreButton.topAnchor.constraint(equalTo: backButton.topAnchor),
            moreButton.widthAnchor.constraint(equalToConstant: 44), moreButton.heightAnchor.constraint(equalToConstant: 44),
            lockButton.topAnchor.constraint(equalTo: backButton.topAnchor),
            caption.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16), caption.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            caption.bottomAnchor.constraint(equalTo: forwardButton.topAnchor, constant: -10),
            dots.centerXAnchor.constraint(equalTo: view.centerXAnchor), dots.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
        ] + [forwardButton, drawButton, deleteButton].flatMap { [
            $0.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -28), $0.widthAnchor.constraint(equalToConstant: 44), $0.heightAnchor.constraint(equalToConstant: 44),
        ] })
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Only on a real size change: a relayout in the middle of a bounce would cut it short.
        if pager.frame.size != CGSize(width: view.bounds.width + gap, height: view.bounds.height) { layoutPages() }
    }

    private func layoutPages() {
        let size = view.bounds.size, step = size.width + gap, range = visible
        pager.bounds.size = CGSize(width: step, height: size.height)
        pager.center = CGPoint(x: step / 2, y: size.height / 2)
        for (i, page) in pages.enumerated() {
            guard range.contains(i) else { page.removeFromSuperview(); continue }
            page.frame = CGRect(x: CGFloat(i - range.lowerBound) * step, y: 0, width: size.width, height: size.height)
            if page.superview == nil { pager.addSubview(page) }
        }
        pager.contentSize = CGSize(width: step * CGFloat(range.count), height: size.height)
        pager.contentOffset = CGPoint(x: CGFloat(index - range.lowerBound) * step, y: 0)
        updateTexts()
    }

    private func updateTexts() {
        let photo = photos[index]
        nameLabel.text = photo.author
        dateLabel.text = String(localized: "viewer.today \(photo.time)")
        titleGlass.accessibilityLabel = "\(photo.author), \(dateLabel.text ?? "")"
        counterLabel.text = String(localized: "viewer.position \(index + 1) \(photos.count)")
        counter.accessibilityLabel = counterLabel.text
        caption.text = photo.caption
        dots.numberOfPages = visible.count
        dots.currentPage = index - visible.lowerBound
        // One photo locks at once. A photo from an album asks first, because under the lock it is too late to add more.
        lockButton.showsMenuAsPrimaryAction = lock == nil && photo.album != nil
    }

    /// One rule before and after locking: a tap hides the controls and brings them back. Under the lock that is just the lock.
    private func updateControls(message: String? = nil, animated: Bool = true) {
        // On its way to the middle and to the corner the lock fades and takes its next place unseen. On the way back it
        // slides aside and draws ⋯ out of its own glass.
        let moves = animated && !controlsHidden && lockButton.alpha > 0 && !place(for: message).isActive
        let slides = moves && lock == nil && message == nil && !UIAccessibility.isReduceMotionEnabled
        let changes = { [self] in
            for control in ordinaryControls where !(slides && control === moreButton) { control.alpha = controlsHidden || lock != nil ? 0 : 1 }
            dots.alpha = lock?.scope == .album && !controlsHidden ? 1 : 0
            if controlsHidden || lock != nil { counter.alpha = 0 }
            if !moves { lockButton.alpha = controlsHidden ? 0 : 1 }
            if controlsHidden { drop?.alpha = 0 }
        }
        // Alpha 0 already blocks touches; this also takes hidden controls away from VoiceOver.
        ordinaryControls.forEach { $0.accessibilityElementsHidden = controlsHidden || lock != nil }
        lockButton.isAccessibilityElement = !controlsHidden
        // Inside a glass container alpha 0 is not enough to leave VoiceOver.
        lockGlass.accessibilityElementsHidden = controlsHidden
        setNeedsStatusBarAppearanceUpdate()
        setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
        if !moves, !controlsHidden || lockButton.alpha == 0 { UIView.performWithoutAnimation { placeLock(message: message) } }
        guard animated else { return changes() }
        if moves {
            if slides { slideLock() } else { moveLock(message: message) }
        }
        UIView.animate(springDuration: 0.35, bounce: UIAccessibility.isReduceMotionEnabled ? 0 : 0.1, options: [.beginFromCurrentState, .allowUserInteraction], animations: changes) { [weak self] _ in
            guard let self, self.controlsHidden else { return }
            UIView.performWithoutAnimation { self.placeLock(message: nil) }
        }
    }

    /// Beside ⋯ with the other buttons, in the corner when it is alone, in the middle while it speaks.
    private func place(for message: String?) -> NSLayoutConstraint {
        message != nil ? lockCentered : lock != nil ? lockAtEdge : lockBesideMore
    }

    private func placeLock(message: String?, updatesIcon: Bool = true) {
        let place = place(for: message)
        lockButton.setMessage(message)
        if message == nil, updatesIcon { lockButton.setClosed(lock != nil, animated: false) }
        for option in [lockBesideMore, lockAtEdge, lockCentered] where option !== place { option.isActive = false }
        place.isActive = true
        view.layoutIfNeeded()
    }

    /// Unlocking: the lock opens in the corner and slides to its place, and ⋯ comes out of it like a drop and follows.
    /// Quick to start and slow to stop. The bounce is that of iOS toolbars, read by Telegram in
    /// NavigationBarGlassAnimation.swift; the spring is a little slower (0.5 s, not 0.42), because the lock goes further.
    ///
    /// The drop only plays ⋯ on its way. The button itself cannot live in the same glass as the lock: its menu would no
    /// longer grow out of it, and VoiceOver would find it under the lock.
    private func slideLock() {
        // The button enlarges its symbol a little and shifts it by a hair, so the drop takes the symbol as it is there.
        let drop = UIVisualEffectView(effect: UIGlassEffect(style: .regular)), dots = UIImageView(image: moreButton.imageView?.image)
        dots.preferredSymbolConfiguration = moreButton.imageView?.preferredSymbolConfiguration
        UIView.performWithoutAnimation {
            // The closed icon stays as it is on screen, or there would be nothing left to open.
            placeLock(message: nil, updatesIcon: false)
            lockButton.transform = CGAffineTransform(translationX: moreButton.bounds.width + 8, y: 0)
            drop.cornerConfiguration = .capsule()
            drop.frame = moreButton.frame
            dots.frame = moreButton.imageView.map { $0.convert($0.bounds, to: moreButton) } ?? drop.bounds
            dots.contentMode = .center
            dots.tintColor = .white
            dots.alpha = 0
            drop.contentView.addSubview(dots)
            // Half the size and off to the edge: exactly behind the lock, not a point of it is visible.
            drop.transform = CGAffineTransform(translationX: 10, y: 0).scaledBy(x: 0.5, y: 0.5)
            lockGlass.contentView.insertSubview(drop, belowSubview: lockButton)
        }
        self.drop = drop
        lockButton.setClosed(false, animated: true)
        UIView.animate(springDuration: 0.5, bounce: 0.25, delay: 0.12, options: .allowUserInteraction) { self.lockButton.transform = .identity }
        UIView.animate(springDuration: 0.5, bounce: 0.25, delay: 0.2, options: .allowUserInteraction) { drop.transform = .identity } completion: { [weak self] _ in
            drop.removeFromSuperview()
            guard let self else { return }
            self.moreButton.alpha = self.controlsHidden || self.lock != nil ? 0 : 1
        }
        UIView.animate(withDuration: 0.25, delay: 0.25, options: [.allowUserInteraction, .curveEaseOut]) { dots.alpha = 1 }
    }

    private func moveLock(message: String?) {
        UIView.animate(withDuration: 0.12) { self.lockButton.alpha = 0 } completion: { [weak self] _ in
            guard let self, !self.controlsHidden else { return }
            UIView.performWithoutAnimation {
                self.placeLock(message: message)
                self.lockButton.transform = UIAccessibility.isReduceMotionEnabled ? .identity : CGAffineTransform(scaleX: 0.86, y: 0.86)
            }
            // A moment later, so that it does not appear through the name that is still leaving.
            UIView.animate(springDuration: 0.35, bounce: 0.2, delay: 0.12, options: .allowUserInteraction) {
                self.lockButton.alpha = 1
                self.lockButton.transform = .identity
            }
        }
    }

    /// For menu items that exist in Telegram but have nothing to do with the lock.
    private func showNote(_ text: String) {
        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: 15, weight: .medium)
        label.textColor = .white
        let glass = UIVisualEffectView(effect: UIGlassEffect(style: .regular))
        glass.cornerConfiguration = .capsule()
        glass.isUserInteractionEnabled = false
        pin(label, in: glass.contentView, insets: NSDirectionalEdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 20))
        glass.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(glass)
        NSLayoutConstraint.activate([
            glass.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            glass.bottomAnchor.constraint(equalTo: forwardButton.topAnchor, constant: -44),
        ])
        UIAccessibility.post(notification: .announcement, argument: text)
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            UIView.animate(withDuration: 0.3) { glass.alpha = 0 } completion: { _ in glass.removeFromSuperview() }
        }
    }

    // MARK: Gestures

    @objc private func singleTap() {
        hideMessage?.cancel()
        controlsHidden.toggle()
        updateControls()
    }

    @objc private func doubleTap(_ tap: UITapGestureRecognizer) {
        let page = pages[index]
        page.toggleZoom(at: tap.location(in: page.imageView))
    }

    /// The photo gives way and comes back, like the last photo in any gallery. No words, no buzz: nobody is told off.
    @objc private func pullWhileLocked(_ pan: UIPanGestureRecognizer) {
        let distance = pan.translation(in: view).y, height = view.bounds.height
        switch pan.state {
        case .changed where !UIAccessibility.isReduceMotionEnabled:
            let give = (1 - 1 / (abs(distance) * 0.3 / height + 1)) * height
            pager.transform = CGAffineTransform(translationX: 0, y: distance < 0 ? -give : give)
        case .ended, .cancelled, .failed:
            UIView.animate(springDuration: 0.45, bounce: 0.12, options: .allowUserInteraction) { self.pager.transform = .identity }
        default: break
        }
    }

    func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
        guard let pan = gesture as? UIPanGestureRecognizer else { return true }
        let speed = pan.velocity(in: view)
        return lock != nil && !pages[index].isZoomed && abs(speed.y) > abs(speed.x)
    }

    /// The counter comes with the finger and leaves two seconds after it, as in Telegram. Never under the lock: "2 of 4"
    /// would tell the guest that there is more to see.
    private func setCounter(shown: Bool) {
        hideCounter?.cancel()
        guard lock == nil, !controlsHidden else { return }
        if shown { return UIView.animate(withDuration: 0.2) { self.counter.alpha = 1 } }
        let hide = DispatchWorkItem { [weak self] in UIView.animate(withDuration: 0.2) { self?.counter.alpha = 0 } }
        hideCounter = hide
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: hide)
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) { setCounter(shown: true) }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard pager.isDragging || pager.isDecelerating else { return }
        show(page: Int((pager.contentOffset.x / pager.bounds.width).rounded()) + visible.lowerBound)
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) { settle() }

    /// A slow drag can stop exactly on a page, and then nothing decelerates.
    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate { settle() }
    }

    private func settle() {
        setCounter(shown: false)
        for (i, page) in pages.enumerated() where i != index { page.setZoomScale(1, animated: false) }
    }

    /// The name, the caption and the number change halfway, not when the photo has stopped.
    private func show(page: Int) {
        guard page != index, visible.contains(page) else { return }
        index = page
        if let scope = lock?.scope { lock = ViewerLock(photoID: photos[page].id, scope: scope) }
        updateTexts()
    }
}

/// Glass that melts together where it touches, as the system's own toolbars do. Around the lock touches fall through.
private final class GlassGroup: UIVisualEffectView {
    init() {
        let effect = UIGlassContainerEffect()
        // Less than the 8 pt between the buttons, so that the drop ends as a circle. Telegram's own value.
        effect.spacing = 7
        super.init(effect: effect)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit === self || hit === contentView ? nil : hit
    }
}
