import XCTest

/// 만든 것 · 고친 것 · 지운 것 · 고정이 앱을 강제로 끄고 다시 켠 뒤에도 남는가.
final class QAPersistenceTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func addSimple(_ app: XCUIApplication, _ title: String) {
        qaOpenAdd(app, title: title)
        qaSave(app)
        XCTAssertTrue(qaRow(app, containing: title).waitForExistence(timeout: 3))
    }

    func testCreatedSurvivesRelaunch() {
        let app = qaFreshApp()
        addSimple(app, "QA Keep")
        qaRelaunch(app)
        XCTAssertTrue(qaRow(app, containing: "QA Keep").waitForExistence(timeout: 5))
    }

    func testEditSurvivesRelaunch() {
        let app = qaFreshApp()
        addSimple(app, "QA Before")
        qaRow(app, containing: "QA Before").tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.tap()
        field.press(forDuration: 1.0)
        if app.menuItems["전체 선택"].waitForExistence(timeout: 2) { app.menuItems["전체 선택"].tap() }
        else if app.buttons["전체 선택"].exists { app.buttons["전체 선택"].tap() }
        field.typeText(XCUIKeyboardKey.delete.rawValue)
        // 혹시 남은 글자는 지운다
        let left = (field.value as? String) ?? ""
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: left.count + 2))
        field.typeText("QA After")
        app.staticTexts["디데이 편집"].tap()
        qaSave(app)
        XCTAssertTrue(qaRow(app, containing: "QA After").waitForExistence(timeout: 3))
        qaRelaunch(app)
        XCTAssertTrue(qaRow(app, containing: "QA After").waitForExistence(timeout: 5))
        XCTAssertFalse(qaRow(app, containing: "QA Before").exists)
    }

    func testDeleteSurvivesRelaunch() {
        let app = qaFreshApp()
        addSimple(app, "QA Gone")
        addSimple(app, "QA Stay")
        qaRow(app, containing: "QA Gone").swipeLeft()
        app.buttons["trash"].tap()
        let confirm = app.alerts.buttons["삭제"]
        if confirm.waitForExistence(timeout: 1) { confirm.tap() }
        sleep(1)
        XCTAssertFalse(qaRow(app, containing: "QA Gone").exists)
        qaRelaunch(app)
        XCTAssertTrue(qaRow(app, containing: "QA Stay").waitForExistence(timeout: 5))
        XCTAssertFalse(qaRow(app, containing: "QA Gone").exists, "지운 항목이 다시 켜니 돌아옴")
    }

    /// 오른쪽으로 밀어 '위젯 고정' 한 항목에 핀이 붙고, 다시 켜도 남는다.
    func testPinSurvivesRelaunch() {
        let app = qaFreshApp()
        addSimple(app, "QA PinA")
        addSimple(app, "QA PinB")
        func pinned(_ t: String) -> Bool { qaRow(app, containing: t).images["pin.fill"].exists }
        qaRow(app, containing: "QA PinB").swipeRight()
        let pin = app.buttons["위젯 고정"]
        XCTAssertTrue(pin.waitForExistence(timeout: 2))
        pin.tap(); sleep(1)
        let s = XCTAttachment(screenshot: app.screenshot()); s.name = "pinned"; s.lifetime = .keepAlways; add(s)
        XCTAssertTrue(pinned("QA PinB"), "고정한 항목에 핀 없음")
        XCTAssertFalse(pinned("QA PinA"), "고정하지 않은 항목에도 핀")
        qaRelaunch(app)
        XCTAssertTrue(qaRow(app, containing: "QA PinB").waitForExistence(timeout: 5))
        XCTAssertTrue(pinned("QA PinB"), "다시 켜니 고정이 풀림")
        XCTAssertFalse(pinned("QA PinA"))
    }
}
