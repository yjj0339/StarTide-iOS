import XCTest

final class StarTideUITests: XCTestCase {
    var app: XCUIApplication!
    override func setUpWithError() throws { continueAfterFailure = false; app = XCUIApplication() }
    private func launch(recovery: Bool = false) {
        app.launchEnvironment["STARTIDE_UI_TEST"] = "1"
        if recovery { app.launchEnvironment["STARTIDE_RECOVERY_TEST"] = "1" }
        app.launchArguments += ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
    }
    private func capture(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
        if let directory = ProcessInfo.processInfo.environment["STARTIDE_SCREENSHOT_DIR"] {
            try? FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
            try? screenshot.pngRepresentation.write(to: URL(fileURLWithPath: directory).appendingPathComponent("\(name).png"))
        }
    }
    func testPrimaryPagesAndSaving() {
        launch()
        XCTAssertTrue(app.buttons["preset-galaxy"].waitForExistence(timeout: 20))
        sleep(3); capture("01-创作")
        app.buttons["preset-nebula"].tap(); sleep(1)
        app.buttons["play-pause"].tap(); XCTAssertTrue(app.buttons["播放星河"].exists)
        app.buttons["play-pause"].tap()
        app.buttons["physics-button"].tap()
        XCTAssertTrue(app.navigationBars["引力与时间"].waitForExistence(timeout: 5)); capture("02-引力与时间")
        app.buttons["physics-done"].tap()
        app.buttons["ai-button"].tap()
        XCTAssertTrue(app.navigationBars["AI 造景"].waitForExistence(timeout: 5)); capture("03-AI造景")
        app.buttons["取消"].tap()
        app.buttons["save-button"].tap()
        let name = app.textFields["scene-name"]; XCTAssertTrue(name.waitForExistence(timeout: 5)); name.tap()
        if let existing = name.value as? String, !existing.isEmpty { name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count)) }
        name.typeText("静谧星海")
        app.buttons["confirm-save"].tap()
        XCTAssertTrue(app.alerts["星潮"].waitForExistence(timeout: 8)); app.alerts["星潮"].buttons["好"].tap()
        app.buttons["tab-1"].tap()
        XCTAssertTrue(app.staticTexts["静谧星海"].waitForExistence(timeout: 5)); capture("04-作品集")
        app.buttons["tab-2"].tap()
        XCTAssertTrue(app.buttons["backup-now"].waitForExistence(timeout: 5)); capture("05-设置")
        app.buttons["backup-now"].tap(); XCTAssertTrue(app.alerts["星潮"].waitForExistence(timeout: 8)); app.alerts["星潮"].buttons["好"].tap()
        app.buttons["manage-backups"].tap()
        XCTAssertTrue(app.navigationBars["安全备份"].waitForExistence(timeout: 5)); capture("06-安全备份")
        let export = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'export-'")).firstMatch
        XCTAssertTrue(export.waitForExistence(timeout: 5)); export.tap()
        XCTAssertTrue(app.descendants(matching: .any)["拷贝"].waitForExistence(timeout: 8)); capture("11-备份分享")
    }
    func testTouchDragCapturesTwoMoments() {
        launch()
        let canvas = app.otherElements["universe-canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 15))
        sleep(2); capture("09-触摸前")
        let start = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.28, dy: 0.38))
        let end = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.72, dy: 0.58))
        start.press(forDuration: 0.5, thenDragTo: end)
        sleep(1); capture("10-触摸后")
        XCTAssertTrue(canvas.exists)
    }
    func testCorruptLibraryRecoveryPath() {
        launch(recovery: true)
        XCTAssertTrue(app.navigationBars["找回我的星海"].waitForExistence(timeout: 15))
        capture("07-数据找回")
        XCTAssertTrue(app.buttons["export-damaged"].exists)
        let restore = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'backup-'")).firstMatch
        XCTAssertTrue(restore.waitForExistence(timeout: 8)); restore.tap()
        app.buttons["校验并恢复"].tap()
        XCTAssertTrue(app.buttons["preset-galaxy"].waitForExistence(timeout: 10))
    }
    func testLightTheme() {
        launch()
        app.buttons["tab-2"].tap()
        let picker = app.buttons["theme-picker"]
        if picker.waitForExistence(timeout: 5) { picker.tap(); app.buttons["浅色"].tap(); app.buttons["tab-0"].tap(); sleep(2); capture("08-浅色创作") }
        else { app.staticTexts["外观"].tap(); app.buttons["浅色"].tap(); app.buttons["tab-0"].tap(); sleep(2); capture("08-浅色创作") }
    }
}
