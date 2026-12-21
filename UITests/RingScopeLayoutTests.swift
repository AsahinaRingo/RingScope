#if targetEnvironment(simulator)
import XCTest

@MainActor
final class RingScopeLayoutTests: XCTestCase {
    private let app = XCUIApplication()

    private func capture(_ name: String) {
        Thread.sleep(forTimeInterval:0.75)
        let shot = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
        print("UI-SIZE \(name) \(app.frame)")
    }

    func testHealthViews() {
        let device = XCUIDevice.shared
        let orientation = device.orientation
        defer { device.orientation = orientation }
        device.orientation = .portrait
        app.launchArguments = ["-previewRing"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Activity"].waitForExistence(timeout:8))
        capture("outer-home")
        app.swipeUp()
        capture("outer-signals")
        let pulse = app.buttons["metric-Optical pulse"]
        XCTAssertTrue(pulse.waitForExistence(timeout:4))
        pulse.tap()
        capture("outer-wave")
        XCTAssertTrue(app.buttons["Older recording"].waitForExistence(timeout:4))
        app.buttons["Older recording"].tap()
        XCTAssertTrue(app.staticTexts["2 of 3"].waitForExistence(timeout:3))
        app.buttons["Newer recording"].tap()
        XCTAssertTrue(app.staticTexts["1 of 3"].waitForExistence(timeout:3))
    }

    func testDashboardShortcuts() throws {
        for sample in ["-previewShort","-previewFullDay"] {
            app.launchArguments = ["-previewRing",sample]
            app.launch()
            XCTAssertTrue(app.staticTexts["Activity"].waitForExistence(timeout:8))
            let activity = app.buttons["jump-Activity"]
            guard activity.exists else { throw XCTSkip("Requires a Duo in a vertical toolbar layout.") }
            activity.tap()
            capture(sample + "-activity")
            XCTAssertTrue(app.buttons["metric-Walking"].isHittable)
            app.buttons["jump-Ring"].tap()
            capture(sample + "-ring")
            XCTAssertTrue(app.buttons["metric-Battery"].isHittable)
            app.buttons["jump-Overview"].tap()
            XCTAssertTrue(app.staticTexts["RingScope"].waitForExistence(timeout:3))
            app.terminate()
        }
    }

    func testOvernightStates() {
        for empty in [true,false] {
            app.launchArguments = ["-previewRing", "-previewOxygen"] + (empty ? ["-previewEmpty"] : [])
            app.launch()
            XCTAssertTrue(app.staticTexts["Automatic"].firstMatch.waitForExistence(timeout:5))
            let message = app.staticTexts["No readings in this period"]
            if empty {
                XCTAssertTrue(message.waitForExistence(timeout:3))
            } else {
                XCTAssertTrue(app.staticTexts["Average"].firstMatch.waitForExistence(timeout:3))
                XCTAssertFalse(message.exists)
            }
            capture(empty ? "oxygen-empty" : "oxygen")
            app.terminate()
        }
    }
}
#endif
