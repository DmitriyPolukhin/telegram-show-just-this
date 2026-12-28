import UIKit

/// One zoomable photo.
final class PhotoPageView: UIScrollView, UIScrollViewDelegate {
    let imageView: UIImageView

    init(photo: Photo) {
        imageView = UIImageView(image: photo.image)
        super.init(frame: .zero)
        delegate = self
        maximumZoomScale = 4
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never
        addSubview(imageView)
        imageView.isAccessibilityElement = true
        imageView.accessibilityLabel = photo.description
        imageView.accessibilityTraits = .image
        imageView.accessibilityIdentifier = "photo.\(photo.id)"
        // Decode now, off the main thread, so the first swipe does not have to wait for it.
        Task { [imageView] in
            if let ready = await imageView.image?.byPreparingForDisplay() { imageView.image = ready }
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    var isZoomed: Bool { zoomScale > minimumZoomScale + 0.01 }

    override var frame: CGRect {
        didSet {
            guard frame.size != oldValue.size, let size = imageView.image?.size, frame.width > 0 else { return }
            zoomScale = 1
            let scale = min(frame.width / size.width, frame.height / size.height)
            imageView.frame = CGRect(x: 0, y: 0, width: size.width * scale, height: size.height * scale)
            contentSize = imageView.frame.size
            center()
        }
    }

    func toggleZoom(at point: CGPoint) {
        if isZoomed { return setZoomScale(1, animated: true) }
        let side = CGSize(width: bounds.width / 2.4, height: bounds.height / 2.4)
        zoom(to: CGRect(x: point.x - side.width / 2, y: point.y - side.height / 2, width: side.width, height: side.height), animated: true)
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }
    func scrollViewDidZoom(_ scrollView: UIScrollView) { center() }

    private func center() {
        contentInset = UIEdgeInsets(top: max(0, (bounds.height - contentSize.height) / 2), left: max(0, (bounds.width - contentSize.width) / 2), bottom: 0, right: 0)
    }
}
