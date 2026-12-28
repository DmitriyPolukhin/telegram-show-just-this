import notify
import XCTest

/// Tries to get out from under the lock in every way a guest might.
/// Swipes are long drags across most of the screen. A busy simulator can swallow the start of a short one, and a lost
/// swipe would pass for a held lock.
final class LockTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
        app.launchArguments = ["-reset"]
        app.launch()
    }

    private var lock: XCUIElement { app.descendants(matching: .any)["lock"].firstMatch }
    private func photo(_ id: String) -> XCUIElement { app.images["photo.\(id)"].firstMatch }
    private func open(_ id: String) {
        app.descendants(matching: .any)["tile.\(id)"].firstMatch.tap()
        XCTAssertTrue(photo(id).waitForExistence(timeout: 5))
        XCTAssertTrue(lock.waitForExistence(timeout: 5))
    }
    /// The simulator forgets an enrolled face when it restarts, and then asks for the passcode instead.
    private func enrollFace() {
        let name = "com.apple.BiometricKit.enrollmentChanged"
        var token: Int32 = 0
        notify_register_check(name, &token)
        notify_set_state(token, 1)
        notify_post(name)
    }
    private func face(_ result: String) {
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName("com.apple.BiometricKit_Sim.pearl.\(result)" as CFString), nil, nil, true)
    }
    private var system: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.springboard") }
    /// Another process draws this card, and queries do not see it. Only the full description does.
    private func waitForFaceID() {
        for _ in 0..<20 where !system.debugDescription.contains("authentication_ui") { sleep(1) }
        XCTAssertTrue(system.debugDescription.contains("authentication_ui"), "Face ID must be asking before a face is shown")
    }
    private func lockSinglePhoto() {
        open("tulip")
        lock.tap()
        XCTAssertTrue(app.buttons["intro.lock"].waitForExistence(timeout: 5)); keep("intro")
        app.buttons["intro.lock"].tap()
        XCTAssertTrue(lock.wait(for: \.label, toEqual: "Unlock to return", timeout: 4))
        XCTAssertTrue(messageIsCentered(), "the message stands in the middle"); keep("message")
        XCTAssertTrue(lock.waitForNonExistence(timeout: 6), "the lock hides by itself"); sleep(1)
    }
    /// Pages exist off screen too, so wait for the one that has settled under the finger.
    private func settled(_ id: String) -> Bool {
        let hittable = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: photo(id))
        return XCTWaiter.wait(for: [hittable], timeout: 6) == .completed
    }
    /// The message is on screen for two seconds and starts moving, so look while it is there.
    private func messageIsCentered() -> Bool {
        for _ in 0..<12 {
            guard let seen = try? lock.snapshot() else { return false }
            if seen.frame.width > 100, abs(seen.frame.midX - app.frame.midX) < 1 { return true }
        }
        return false
    }
    private enum Way { case left, right, up, down }
    private func drag(_ way: Way) {
        let (from, to): (CGVector, CGVector) = switch way {
        case .left: (CGVector(dx: 0.92, dy: 0.5), CGVector(dx: 0.12, dy: 0.5))
        case .right: (CGVector(dx: 0.12, dy: 0.5), CGVector(dx: 0.92, dy: 0.5))
        case .up: (CGVector(dx: 0.5, dy: 0.75), CGVector(dx: 0.5, dy: 0.2))
        case .down: (CGVector(dx: 0.5, dy: 0.3), CGVector(dx: 0.5, dy: 0.85))
        }
        app.coordinate(withNormalizedOffset: from).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: to))
    }
    /// On screen for two seconds, in the middle, and right by the time the photo has stopped.
    private func counterShows(_ number: String) -> Bool {
        for _ in 0..<14 {
            if let seen = try? app.otherElements["counter"].snapshot(), seen.label == number, abs(seen.frame.midX - app.frame.midX) < 1 { return true }
        }
        return false
    }
    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testWithoutLockTheRingIsThreeSwipesAway() {
        keep("chat")
        open("tulip"); keep("viewer")
        XCTAssertEqual(app.otherElements["title"].frame.midX, app.frame.midX, accuracy: 1, "the owner stands in the middle")
        XCTAssertFalse(app.otherElements["counter"].exists, "the number shows only while paging")
        for (id, number) in [("sea", "2 of 4"), ("beach", "3 of 4"), ("ring", "4 of 4")] {
            // A busy Mac can hold the simulator for longer than a swipe lasts. A person would just swipe again.
            for _ in 0..<3 {
                drag(.left)
                if counterShows(number) { break }
            }
            XCTAssertTrue(counterShows(number), number); keep("counter-\(id)")
            XCTAssertTrue(settled(id))
        }
        XCTAssertTrue(app.otherElements["counter"].waitForNonExistence(timeout: 5), "and leaves after two seconds")
        XCTAssertTrue(settled("ring")); keep("ring")
        drag(.down)
        XCTAssertTrue(app.descendants(matching: .any)["tile.tulip"].firstMatch.waitForExistence(timeout: 5))
    }

    func testMenuHasTelegramsItems() {
        open("tulip")
        app.buttons["viewer.more"].tap()
        for item in ["View in Chat", "Create Sticker", "Save Image", "Reply", "Delete"] {
            XCTAssertTrue(app.buttons[item].firstMatch.waitForExistence(timeout: 4), item)
        }
        keep("more-menu")
        app.buttons["Save Image"].tap()
        XCTAssertTrue(app.staticTexts["Not part of this demo"].waitForExistence(timeout: 3))
        app.buttons["viewer.more"].tap()
        app.buttons["Reply"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["tile.tulip"].firstMatch.waitForExistence(timeout: 5))
    }

    func testNoWayOutOfALockedPhoto() {
        lockSinglePhoto(); keep("locked")
        let swipes: [() -> Void] = [{ self.drag(.left) }, { self.drag(.right) }, { self.drag(.down) }, { self.drag(.up) }]
        // Twice: a swipe that got lost would pass for a lock that held.
        for swipe in swipes + swipes {
            swipe()
            XCTAssertTrue(settled("tulip"))
            XCTAssertFalse(lock.exists, "a swipe does not bring the lock")
            XCTAssertFalse(app.otherElements["counter"].exists, "nor a number that tells there are more")
            XCTAssertFalse(app.buttons["viewer.forward"].exists)
        }
        for id in ["sea", "beach", "ring"] { XCTAssertFalse(photo(id).exists, "\(id) is absent, not covered") }
        XCTAssertFalse(app.descendants(matching: .any)["tile.ring"].exists)
        XCTAssertFalse(app.buttons["viewer.back"].exists)

        photo("tulip").doubleTap()
        photo("tulip").doubleTap()
        XCTAssertFalse(lock.waitForExistence(timeout: 1), "zooming does not bring the lock")
    }

    func testTapShowsAndHidesTheLock() {
        lockSinglePhoto()
        photo("tulip").tap()
        XCTAssertTrue(lock.waitForExistence(timeout: 3)); sleep(1); keep("lock-shown")
        XCTAssertEqual(lock.frame.maxX, app.frame.maxX - 16, accuracy: 1, "alone, the lock takes the corner")
        XCTAssertFalse(app.buttons["viewer.back"].exists)
        XCTAssertFalse(app.buttons["viewer.more"].exists)
        photo("tulip").tap()
        XCTAssertTrue(lock.waitForNonExistence(timeout: 3))
    }

    func testLockSurvivesLeavingAndRelaunch() {
        lockSinglePhoto()
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(photo("tulip").waitForExistence(timeout: 5))
        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(photo("tulip").waitForExistence(timeout: 5)); keep("relaunched")
        XCTAssertFalse(lock.exists)
        XCTAssertFalse(app.descendants(matching: .any)["tile.ring"].exists)
    }

    func testUnlockingBringsEverythingBack() {
        lockSinglePhoto()
        photo("tulip").tap()
        XCTAssertTrue(lock.waitForExistence(timeout: 3))
        lock.tap()
        XCTAssertTrue(app.otherElements["Face ID"].waitForExistence(timeout: 3))
        usleep(300_000); keep("face-id-demo")
        let more = app.buttons["viewer.more"]
        XCTAssertTrue(more.waitForExistence(timeout: 6)); sleep(1); keep("unlocked")
        XCTAssertEqual(lock.frame.maxX, more.frame.minX - 8, accuracy: 1, "the lock is back beside the other buttons")
        XCTAssertTrue(settled("tulip"))
        more.tap()
        XCTAssertTrue(app.buttons["Save Image"].waitForExistence(timeout: 4), "⋯ still opens its menu"); keep("menu-after-unlock")
        app.buttons["Save Image"].tap()
        XCTAssertTrue(app.staticTexts["Not part of this demo"].waitForExistence(timeout: 3))
    }

    func testOnlyTheOwnerOpensTheLock() {
        app.terminate()
        enrollFace()
        app.launchArguments = ["-reset", "-systemFaceID"]
        app.launch()
        lockSinglePhoto()
        photo("tulip").tap()
        lock.tap()
        waitForFaceID(); keep("face-id")
        face("nomatch")
        let refusal = system.alerts.firstMatch
        XCTAssertTrue(refusal.waitForExistence(timeout: 10), "the system says the face was not recognized"); keep("face-rejected")
        face("nomatch")
        sleep(2)
        XCTAssertFalse(app.buttons["viewer.back"].exists, "a stranger stays under the lock")
        // Retry first, Cancel last.
        refusal.buttons.element(boundBy: refusal.buttons.count - 1).tap()
        XCTAssertTrue(refusal.waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.buttons["viewer.back"].exists, "cancelling is not a way out")
        XCTAssertTrue(settled("tulip"))

        lock.tap()
        waitForFaceID()
        face("match")
        XCTAssertTrue(app.buttons["viewer.back"].waitForExistence(timeout: 6))
        app.buttons["viewer.back"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["tile.ring"].firstMatch.waitForExistence(timeout: 5))
    }

    func testAlbumStaysInsideItself() {
        open("sea")
        lock.tap(); sleep(1); keep("album-menu")
        app.buttons["Whole Album"].tap()
        app.buttons["intro.lock"].tap()
        XCTAssertTrue(lock.waitForNonExistence(timeout: 6))
        drag(.left)
        XCTAssertTrue(settled("beach")); keep("album-locked")
        drag(.left)
        XCTAssertTrue(settled("beach"))
        XCTAssertFalse(photo("ring").exists)
        drag(.right); drag(.right)
        XCTAssertTrue(settled("sea"))
        XCTAssertFalse(photo("tulip").exists)
    }
}
