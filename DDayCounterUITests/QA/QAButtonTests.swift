import XCTest

/// 주요 화면의 버튼을 하나씩 눌러 반응 · 돌아갈 길이 있는지 본다.
/// 바깥으로 나가는 링크 · 리뷰 요청은 누르지 않고 있는지만 본다.
final class QAButtonTests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    func openSupport(_ app: XCUIApplication) {
        app.buttons["info.circle"].firstMatch.tap()
        XCTAssertTrue(app.buttons["완료"].waitForExistence(timeout: 3), "지원 화면이 안 뜸")
    }

    /// 지원 화면 안의 각 버튼: 눌러서 새 화면이 뜨고, 돌아올 수 있어야 한다.
    func testSupportScreenButtons() {
        let app = qaFreshApp()
        openSupport(app)
        XCTAssertTrue(app.links["개인정보 처리방침"].exists)
        XCTAssertTrue(app.links["지원 페이지"].exists)
        XCTAssertTrue(app.buttons["리뷰 남기기"].exists)
        XCTAssertTrue(app.staticTexts["2026.50.2 (5)"].exists, "버전 표시")

        for name in ["피드백 보내기", "Siri와 단축어", "백업 및 복원"] {
            let b = app.buttons[name].firstMatch
            XCTAssertTrue(b.waitForExistence(timeout: 3), "\(name) 버튼 없음")
            let before = app.debugDescription
            b.tap(); sleep(2)
            qaDump(app, "BTN-\(name)")
            XCTAssertNotEqual(before, app.debugDescription, "\(name) 를 눌러도 반응 없음")
            XCTAssertEqual(app.state, .runningForeground, "\(name) 를 누르니 앱이 꺼짐")
            // 돌아가기
            let back = app.navigationBars.buttons.matching(NSPredicate(format: "label IN {'지원','뒤로','Back','닫기','취소','완료'}")).firstMatch
            let navBack = app.navigationBars.buttons.matching(NSPredicate(format: "label == '지원' AND identifier != 'info.circle'")).firstMatch
            if navBack.exists && navBack.isHittable { navBack.tap() }
            else if back.exists { back.tap() }
            else { app.swipeDown(velocity: .fast) }
            sleep(2)
            XCTAssertTrue(app.buttons[name].firstMatch.waitForExistence(timeout: 3), "\(name) 화면에서 지원 화면으로 돌아올 길이 없음")
        }
        app.buttons["완료"].tap()
        XCTAssertTrue(app.navigationBars.buttons["디데이 추가하기"].waitForExistence(timeout: 3), "완료를 눌러도 지원 화면이 안 닫힘")
    }

    /// 목록 아래 '새 화면 미리 써 보기' 와 Siri 안내 카드.
    func testMainExtraButtons() {
        let app = qaFreshApp()
        let preview = app.buttons["새 화면 미리 써 보기"]
        if preview.waitForExistence(timeout: 3) {
            preview.tap(); sleep(2)
            qaDump(app, "BTN-preview")
            XCTAssertEqual(app.state, .runningForeground)
            let back = app.buttons["예전 화면으로 돌아가기"]
            XCTAssertTrue(back.exists, "미리 써 보기 화면에 돌아가는 버튼이 없음")
            // 새 화면에서도 추가 · 지원 버튼이 반응하는지
            app.buttons["디데이 추가하기"].firstMatch.tap(); sleep(2)
            XCTAssertTrue(app.buttons["취소"].firstMatch.waitForExistence(timeout: 3), "새 화면에서 + 가 반응 없음")
            app.buttons["취소"].firstMatch.tap(); sleep(1)
            back.tap(); sleep(2)
            XCTAssertTrue(app.buttons["새 화면 미리 써 보기"].waitForExistence(timeout: 3), "예전 화면으로 못 돌아옴")
        }
        let all = app.buttons["모두 보기"]
        if all.exists {
            all.tap(); sleep(2)
            qaDump(app, "BTN-allshortcuts")
            XCTAssertEqual(app.state, .runningForeground)
            let close = app.buttons.matching(NSPredicate(format: "label IN {'닫기','완료','디데이'}")).firstMatch
            if app.navigationBars.buttons["디데이"].exists { app.navigationBars.buttons["디데이"].tap() }
            else if close.exists { close.tap() } else { app.swipeDown(velocity: .fast) }
            sleep(2)
            XCTAssertTrue(app.navigationBars.buttons["디데이 추가하기"].waitForExistence(timeout: 3), "모두 보기에서 돌아올 길이 없음")
        }
    }

    /// 추가 시트의 아이콘 · 카운트 방식 · 색상이 눌리고 저장된다.
    func testAddSheetOptionsApply() {
        let app = qaFreshApp()
        qaOpenAdd(app, title: "QA Opt")
        app.swipeUp(); sleep(1)
        app.buttons["지난 날 (며칠째)"].tap()
        XCTAssertTrue(app.buttons["지난 날 (며칠째)"].isSelected, "카운트 방식이 안 바뀜")
        let plane = app.staticTexts["✈️"]
        if plane.exists { plane.tap() }
        qaShot(app, "addOptions")
        qaSave(app)
        let row = qaRow(app, containing: "QA Opt")
        XCTAssertTrue(row.waitForExistence(timeout: 3))
        XCTAssertTrue(row.label.contains("✈️"), "고른 아이콘이 목록에 안 보임: \(row.label)")
        print("COUNTMODE_ROW \(row.label)")
    }
}
