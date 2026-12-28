#if targetEnvironment(simulator)
import UIKit

/// The simulator has no camera: it shows Face ID as a blank card and waits for a command from its menu.
/// So that the demo can be clicked through, this plays the look of Face ID in the Dynamic Island and always agrees.
/// The look follows iOS: a white face, then a check mark in system green. The place is the island, at the top; iPhones
/// with a notch show it in the middle of the screen instead.
/// It is compiled for the simulator only. An iPhone uses the real thing, and so does the simulator with `-systemFaceID`.
@MainActor
enum SimulatedFaceID {
    nonisolated static var isOn: Bool { !ProcessInfo.processInfo.arguments.contains("-systemFaceID") }

    static func recognize() async -> Bool {
        guard let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { return true }
        let small = CGRect(x: window.bounds.midX - 48, y: 14, width: 96, height: 37)
        let large = CGRect(x: window.bounds.midX - 72, y: 14, width: 144, height: 144)
        let island = UIView(frame: small)
        island.backgroundColor = .black
        island.layer.cornerRadius = 18
        island.layer.cornerCurve = .continuous
        island.isAccessibilityElement = true
        island.accessibilityLabel = "Face ID"
        let glyph = UIView(frame: CGRect(origin: .zero, size: large.size))
        glyph.alpha = 0
        let face = symbol("faceid", .white), check = symbol("checkmark.circle", UIColor.systemGreen.resolvedColor(with: .init(userInterfaceStyle: .dark)))
        for icon in [face, check] {
            icon.frame = glyph.bounds
            glyph.addSubview(icon)
        }
        check.alpha = 0
        check.transform = CGAffineTransform(scaleX: 0.7, y: 0.7)
        island.clipsToBounds = true
        island.addSubview(glyph)
        window.addSubview(island)

        UIView.animate(springDuration: 0.45, bounce: 0.2) {
            island.frame = large
            island.layer.cornerRadius = 44
            glyph.alpha = 1
        }
        face.addSymbolEffect(.pulse, options: .repeating)
        try? await Task.sleep(for: .seconds(1.1))
        UIView.animate(withDuration: 0.12) { face.alpha = 0 }
        UIView.animate(springDuration: 0.35, bounce: 0.35, delay: 0.08) {
            check.alpha = 1
            check.transform = .identity
        }
        try? await Task.sleep(for: .seconds(0.8))
        UIView.animate(springDuration: 0.4, bounce: 0.1) {
            island.frame = small
            island.layer.cornerRadius = 18
            glyph.center = CGPoint(x: small.width / 2, y: small.height / 2)
            glyph.transform = CGAffineTransform(scaleX: 0.3, y: 0.3)
            glyph.alpha = 0
        } completion: { _ in island.removeFromSuperview() }
        return true
    }

    private static func symbol(_ name: String, _ color: UIColor) -> UIImageView {
        let view = UIImageView(image: UIImage(systemName: name))
        view.preferredSymbolConfiguration = .init(pointSize: 58, weight: .regular)
        view.tintColor = color
        view.contentMode = .center
        return view
    }
}
#endif
