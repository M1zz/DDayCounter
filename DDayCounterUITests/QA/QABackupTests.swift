import XCTest

/// 릴리즈노트 약속: 백업하고, 지난 백업으로 언제든 되돌릴 수 있다.
final class QABackupTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func openBackup(_ app: XCUIApplication) {
        app.buttons["info.circle"].firstMatch.tap()
        let b = app.buttons["백업 및 복원"]
        XCTAssertTrue(b.waitForExistence(timeout: 3))
        b.tap()
        XCTAssertTrue(app.buttons["지금 백업"].waitForExistence(timeout: 3))
    }

    func closeBackup(_ app: XCUIApplication) {
        let navBack = app.navigationBars.buttons.matching(NSPredicate(format: "label == '지원' AND identifier != 'info.circle'")).firstMatch
        if navBack.exists { navBack.tap(); sleep(1) }
        app.buttons["완료"].firstMatch.tap(); sleep(1)
    }

    /// 지금 백업 → 항목 지움 → 그 백업으로 되돌림 → 항목이 돌아오고, 다시 켜도 있다.
    func testBackupThenRestoreBringsItemBack() {
        let app = qaFreshApp()
        qaOpenAdd(app, title: "QA Backup")
        qaSave(app)
        XCTAssertTrue(qaRow(app, containing: "QA Backup").waitForExistence(timeout: 3))

        openBackup(app)
        app.buttons["지금 백업"].tap(); sleep(2)
        qaDump(app, "BK-after-backup")
        let ok = app.alerts.buttons.firstMatch
        if ok.exists { ok.tap(); sleep(1) }
        XCTAssertFalse(app.staticTexts["아직 백업이 없어요"].exists, "지금 백업을 눌러도 백업 목록이 비어 있음")
        closeBackup(app)

        qaClearAll(app)
        XCTAssertFalse(qaRow(app, containing: "QA Backup").exists)

        openBackup(app)
        // 이 기기의 백업 목록 첫 줄 (방금 만든 것)
        let entry = app.cells.buttons.matching(NSPredicate(format: "label CONTAINS '1개' OR label CONTAINS '개' OR label CONTAINS ':'")).firstMatch
        qaDump(app, "BK-list")
        XCTAssertTrue(entry.waitForExistence(timeout: 3), "되돌릴 백업 줄을 못 찾음")
        entry.tap(); sleep(2)
        qaDump(app, "BK-entry")
        let restore = app.buttons.matching(NSPredicate(format: "label CONTAINS '복원' OR label CONTAINS '되돌리'")).allElementsBoundByIndex.last
        if let r = restore, r.exists { r.tap(); sleep(2) }
        let confirm = app.alerts.buttons.matching(NSPredicate(format: "label CONTAINS '복원' OR label CONTAINS '되돌리'")).firstMatch
        if confirm.waitForExistence(timeout: 2) { confirm.tap(); sleep(2) }
        qaDump(app, "BK-restored")
        if app.alerts.buttons.firstMatch.exists { app.alerts.buttons.firstMatch.tap() }
        if !app.navigationBars.buttons["디데이 추가하기"].isHittable { closeBackup(app) }
        XCTAssertTrue(qaRow(app, containing: "QA Backup").waitForExistence(timeout: 5), "되돌렸는데 지운 항목이 돌아오지 않음")
        qaRelaunch(app)
        XCTAssertTrue(qaRow(app, containing: "QA Backup").waitForExistence(timeout: 5), "되돌린 항목이 다시 켜니 없음")
    }
}
