import XCTest

final class StarTideUITests: XCTestCase {
    var app: XCUIApplication!
    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }
    private func launch(recovery: Bool = false) {
        app.launchEnvironment["STARTIDE_UI_TEST"] = "1"
        if recovery { app.launchEnvironment["STARTIDE_RECOVERY_TEST"] = "1" }
        app.launchArguments += ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
    }
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
    private func button(_ identifier: String, timeout: TimeInterval = 8) -> XCUIElement {
        let element = app.buttons[identifier]
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "未找到按钮：\(identifier)")
        return element
    }
    private func chooseTheme(_ title: String) {
        button("tab-2").tap()
        button("theme-picker").tap()
        let option = app.buttons[title]
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        option.tap()
        button("tab-0").tap()
        XCTAssertTrue(button("preset-galaxy").waitForExistence(timeout: 5))
        sleep(3)
    }
    func testPrimaryPagesAndSaving() {
        launch()
        XCTAssertTrue(app.buttons["preset-galaxy"].waitForExistence(timeout: 20))
        sleep(3)
        capture("01-创作")
        button("preset-nebula").tap()
        button("play-pause").tap()
        XCTAssertTrue(app.buttons["播放星河"].waitForExistence(timeout: 5))
        capture("01c-暂停与星云")
        button("play-pause").tap()
        XCTAssertTrue(app.buttons["暂停星河"].waitForExistence(timeout: 5))
        button("physics-button").tap()
        XCTAssertTrue(app.navigationBars["引力与时间"].waitForExistence(timeout: 5))
        capture("02-引力与时间")
        button("physics-done").tap()
        XCTAssertTrue(app.buttons["ai-button"].waitForExistence(timeout: 5))
        button("ai-button").tap()
        XCTAssertTrue(app.navigationBars["AI 造景"].waitForExistence(timeout: 5))
        capture("03-AI造景")
        app.buttons["取消"].tap()
        button("save-button").tap()
        let name = app.textFields["scene-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        if let existing = name.value as? String, !existing.isEmpty {
            name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count))
        }
        name.typeText("静谧星海")
        button("confirm-save").tap()
        XCTAssertTrue(app.alerts["星潮"].waitForExistence(timeout: 8))
        app.alerts["星潮"].buttons["好"].tap()
        button("tab-1").tap()
        XCTAssertTrue(app.staticTexts["静谧星海"].waitForExistence(timeout: 5))
        capture("04-作品集")
        button("tab-2").tap()
        XCTAssertTrue(app.buttons["backup-now"].waitForExistence(timeout: 5))
        capture("05-设置")
        button("backup-now").tap()
        XCTAssertTrue(app.alerts["星潮"].waitForExistence(timeout: 8))
        app.alerts["星潮"].buttons["好"].tap()
        button("manage-backups").tap()
        XCTAssertTrue(app.navigationBars["安全备份"].waitForExistence(timeout: 5))
        capture("06-安全备份")
        let export = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'export-'")).firstMatch
        XCTAssertTrue(export.waitForExistence(timeout: 5))
        export.tap()
        let share = app.descendants(matching: .any)["share-sheet"]
        if !share.waitForExistence(timeout: 10) {
            capture("11-备份分享未出现")
            XCTFail("系统分享控制器未出现")
        }
        capture("11-备份分享")
    }
    func testTouchDragCapturesTwoMoments() {
        launch()
        let canvas = app.otherElements["universe-canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 15))
        sleep(2)
        capture("09-触摸前")
        let start = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.28, dy: 0.38))
        let end = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.72, dy: 0.58))
        start.press(forDuration: 0.8, thenDragTo: end)
        sleep(1)
        capture("10-触摸后")
        XCTAssertTrue(canvas.exists)
    }
    func testCorruptLibraryRecoveryPath() {
        launch(recovery: true)
        XCTAssertTrue(app.navigationBars["找回我的星海"].waitForExistence(timeout: 15))
        capture("07-数据找回")
        XCTAssertTrue(app.buttons["export-damaged"].exists)
        let restore = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'backup-'")).firstMatch
        XCTAssertTrue(restore.waitForExistence(timeout: 8))
        restore.tap()
        let confirm = app.buttons["confirm-restore"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 8))
        capture("07b-恢复确认")
        confirm.tap()
        XCTAssertTrue(app.alerts["星潮"].waitForExistence(timeout: 10))
        capture("07c-恢复完成")
        app.alerts["星潮"].buttons["好"].tap()
        XCTAssertTrue(app.buttons["preset-galaxy"].waitForExistence(timeout: 10))
        capture("07d-恢复后的创作")
    }
    func testLightTheme() {
        launch()
        chooseTheme("浅色")
        capture("08-浅色创作")
    }
    func testDarkThemeAndPresets() {
        launch()
        chooseTheme("深色")
        capture("12-深色创作")
        button("preset-nebula").tap()
        sleep(2)
        capture("13-深星云")
        button("preset-binary").tap()
        sleep(2)
        capture("14-双星")
        button("preset-halo").tap()
        sleep(2)
        capture("15-光环")
    }
}
