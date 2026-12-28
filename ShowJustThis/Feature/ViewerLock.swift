import Foundation
import LocalAuthentication

/// What stays visible while the phone is in someone else's hands.
struct ViewerLock: Codable, Equatable {
    enum Scope: String, Codable { case photo, album }

    var photoID: String
    var scope: Scope
}

/// Keeps the lock across relaunches: closing the app must not be a way out.
enum ViewerLockStore {
    private static let lockKey = "viewerLock"
    private static let introKey = "viewerLockIntroSeen"

    static var current: ViewerLock? {
        get { UserDefaults.standard.data(forKey: lockKey).flatMap { try? JSONDecoder().decode(ViewerLock.self, from: $0) } }
        set { UserDefaults.standard.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: lockKey) }
    }

    static var introSeen: Bool {
        get { UserDefaults.standard.bool(forKey: introKey) }
        set { UserDefaults.standard.set(newValue, forKey: introKey) }
    }
}

/// Face ID or Touch ID, then the iPhone passcode. The system draws the prompts, including "Face Not Recognized".
enum OwnerAuth {
    static var isAvailable: Bool {
        #if targetEnvironment(simulator)
        if SimulatedFaceID.isOn { return true }
        #endif
        return LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    @MainActor static func confirm() async -> Bool {
        #if targetEnvironment(simulator)
        if SimulatedFaceID.isOn { return await SimulatedFaceID.recognize() }
        #endif
        let reason = String(localized: "lock.reason")
        return (try? await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }
}
