import XCTest

/// Uses the app like a person would, slowly enough to film.
final class DemoTests: XCTestCase {
    @MainActor
    func testDemo() {
        continueAfterFailure = true
        let app = XCUIApplication()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        app.launch()
        sleep(3)
        print("DEMO-TREE", app.debugDescription)

        app.buttons["Clean it up"].tap()
        sleep(12)
        report(app, "after clean 1")

        let field = app.textViews.firstMatch.exists ? app.textViews.firstMatch : app.textFields.firstMatch
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.9)).tap()
        let old = (field.value as? String) ?? ""
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count + 5))
        field.typeText("uh what time does the the store close")
        sleep(1)
        app.swipeDown()
        let clean = app.buttons["Clean it up"]
        if clean.isHittable { clean.tap() }
        sleep(10)
        report(app, "after clean 2")

        let record = app.buttons["Record"]
        if record.exists { record.tap() }
        for _ in 0..<2 {
            let allow = springboard.buttons["Allow"]
            if allow.waitForExistence(timeout: 5) { sleep(1); allow.tap() }
        }
        sleep(5)
        report(app, "after record")
        let stop = app.buttons["Stop and clean up"]
        if stop.exists { stop.tap(); sleep(6); report(app, "after stop") }
    }

    @MainActor
    private func report(_ app: XCUIApplication, _ step: String) {
        print("DEMO-STATE [\(step)]", app.staticTexts.allElementsBoundByIndex.map(\.label))
    }
}
