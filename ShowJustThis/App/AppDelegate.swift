import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        if ProcessInfo.processInfo.arguments.contains("-reset") {
            ViewerLockStore.current = nil
            ViewerLockStore.introSeen = false
        }
        return true
    }

    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        self.window = window
        let chat = ChatViewController()
        // A saved lock opens straight to its photo. The chat is never the first frame.
        if let lock = ViewerLockStore.current, let index = Photo.demo.firstIndex(where: { $0.id == lock.photoID }) {
            let viewer = PhotoViewerController(photos: Photo.demo, index: index, lock: lock)
            viewer.onClose = { [weak window] in window?.rootViewController = chat }
            window.rootViewController = viewer
        } else {
            window.rootViewController = chat
        }
        window.makeKeyAndVisible()
    }
}
