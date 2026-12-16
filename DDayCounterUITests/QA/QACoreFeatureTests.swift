import XCTest

/// 스토어가 약속한 핵심 기능: 음력 날짜를 적으면 양력 날짜와 남은 날을 계산한다.
/// 기준일: 실행일 2026-12-16 (음력 11월 8일). 날짜 기대값은 한국천문연구원 음양력 기준.
final class QACoreFeatureTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func preview(_ app: XCUIApplication) -> String {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '다음 돌아오는 날' OR label BEGINSWITH '양력'")).allElementsBoundByIndex.map(\.label).joined(separator: " | ")
    }

    /// 음력 2026-1-1(설날) → 양력 2026-02-17(화). 반복 끔 → 지난 날 D+302.
    func testLunarNewYear2026ConvertsToFeb17() {
        let app = qaFreshApp()
        qaOpenAdd(app, title: "QA Seollal26")
        app.buttons["음력"].firstMatch.tap()
        qaPickMenuItem(app, opener: "음력 연도", item: "2026년")
        qaPickMenuItem(app, opener: "음력 월", item: "1월")
        qaPickMenuItem(app, opener: "음력 일", item: "1일")
        qaSetRepeat(app, false)
        XCTAssertTrue(app.staticTexts["2026년 2월 17일 (화)"].exists, "미리보기 양력: \(preview(app))")
        qaSave(app)
        let row = qaRow(app, containing: "QA Seollal26")
        XCTAssertTrue(row.waitForExistence(timeout: 3))
        XCTAssertTrue(row.label.contains("2026년 2월 17일"), row.label)
        XCTAssertTrue(row.label.contains("D+302"), row.label)
    }

    /// 매년 반복 추석(음 8.15): 올해 것이 지났으니 2027-09-15(수), D-273 으로 넘어가야 한다.
    func testYearlyChuseokRollsToNextYear() {
        let app = qaFreshApp()
        qaOpenAdd(app, title: "QA Chuseok")
        app.buttons["음력"].firstMatch.tap()
        qaPickMenuItem(app, opener: "음력 연도", item: "2026년")
        qaPickMenuItem(app, opener: "음력 월", item: "8월")
        qaPickMenuItem(app, opener: "음력 일", item: "15일")
        qaSetRepeat(app, true)
        qaSave(app)
        let row = qaRow(app, containing: "QA Chuseok")
        XCTAssertTrue(row.waitForExistence(timeout: 3))
        XCTAssertTrue(row.label.contains("2027년 9월 15일"), row.label)
        XCTAssertTrue(row.label.contains("D-273"), row.label)
        XCTAssertFalse(row.label.contains("D+"), "지난 날로 쌓이면 안 됨: \(row.label)")
    }

    /// 다음 설날(음 1.1 매년): 한국 음력으로 2027-02-07(일), D-53.
    /// (중국 음력 기준이면 2월 6일로 하루 어긋난다)
    func testNextLunarNewYearUsesKoreanCalendar() {
        let app = qaFreshApp()
        qaOpenAdd(app, title: "QA Seollal27")
        app.buttons["음력"].firstMatch.tap()
        qaPickMenuItem(app, opener: "음력 월", item: "1월")
        qaPickMenuItem(app, opener: "음력 일", item: "1일")
        qaSetRepeat(app, true)
        qaSave(app)
        let row = qaRow(app, containing: "QA Seollal27")
        XCTAssertTrue(row.waitForExistence(timeout: 3))
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = "seollal27"; a.lifetime = .keepAlways; add(a)
        XCTAssertTrue(row.label.contains("2027년 2월 7일"), row.label)
        XCTAssertTrue(row.label.contains("D-53"), row.label)
    }

    /// 윤달: 2025년 윤6월 1일 → 양력 2025-07-25(금).
    /// 매년 반복이면 윤6월이 없는 2027년엔 평달 6월 1일(2027-07-04 일)로 맞춘다.
    func testLeapMonthCanBeChosen() {
        let app = qaFreshApp()
        qaOpenAdd(app, title: "QA Leap")
        app.buttons["음력"].firstMatch.tap()
        qaPickMenuItem(app, opener: "음력 연도", item: "2025년")
        qaPickMenuItem(app, opener: "음력 월", item: "6월")
        qaPickMenuItem(app, opener: "음력 일", item: "1일")
        let leap = app.switches["윤달"]
        XCTAssertTrue(leap.waitForExistence(timeout: 3), "윤달이 있는 2025년 6월인데 윤달 스위치가 없음")
        if leap.switches.firstMatch.exists { leap.switches.firstMatch.tap() } else { leap.tap() }
        sleep(1)
        qaSetRepeat(app, true)
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "leap"; shot.lifetime = .keepAlways; add(shot)
        XCTAssertTrue(app.staticTexts["2025년 7월 25일 (금)"].exists, "윤6월 1일의 양력: \(preview(app))")
        XCTAssertTrue(app.staticTexts["2027년 7월 4일 (일)"].exists, "윤달 없는 해의 다음 날: \(preview(app))")
        qaSave(app)
        let row = qaRow(app, containing: "QA Leap")
        XCTAssertTrue(row.waitForExistence(timeout: 3))
        XCTAssertTrue(row.label.contains("2027년 7월 4일"), row.label)
    }

    /// 생년(음력 연도)을 넣으면 몇 번째 생일인지: 2021년생 → 이번이 5번째.
    func testBirthYearShowsOrdinal() {
        let app = qaFreshApp()
        qaOpenAdd(app, title: "QA Baby")
        app.buttons["음력"].firstMatch.tap()
        qaPickMenuItem(app, opener: "음력 연도", item: "2021년")
        qaPickMenuItem(app, opener: "음력 월", item: "11월")
        qaPickMenuItem(app, opener: "음력 일", item: "8일")
        qaSetRepeat(app, true)
        qaSave(app)
        let row = qaRow(app, containing: "QA Baby")
        XCTAssertTrue(row.waitForExistence(timeout: 3))
        XCTAssertTrue(row.label.contains("D-DAY"), row.label)
        print("ORDINAL_IN_LIST \(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '번째'")).count) \(row.label)")
        // 다시 열었을 때 몇 번째인지 보이는가 (저장된 생년이 살아 있는가)
        row.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '5번째'")).firstMatch.waitForExistence(timeout: 3), "저장 뒤 다시 연 화면에 '5번째' 없음")
    }

    /// 관계를 붙이면 목록에 함께 보인다.
    func testRelationShownInList() {
        let app = qaFreshApp()
        qaOpenAdd(app, title: "QA Rel")
        app.swipeUp()
        app.buttons["할머니"].firstMatch.tap()
        let relField = app.textFields.matching(NSPredicate(format: "placeholderValue CONTAINS '직접 입력'")).firstMatch
        XCTAssertEqual(relField.value as? String, "할머니", "관계 칩을 눌러도 관계 칸이 안 채워짐")
        qaSave(app)
        let row = qaRow(app, containing: "QA Rel")
        XCTAssertTrue(row.waitForExistence(timeout: 3))
        let cellTexts = app.cells.containing(.button, identifier: row.identifier).staticTexts.allElementsBoundByIndex.map(\.label)
        let shown = row.label.contains("할머니") || app.staticTexts.matching(NSPredicate(format: "label CONTAINS '할머니'")).count > 0
        let s = XCTAttachment(screenshot: app.screenshot()); s.name = "relation"; s.lifetime = .keepAlways; add(s)
        XCTAssertTrue(shown, "목록에 관계가 안 보임: \(row.label) \(cellTexts)")
    }

    /// 양력 날짜도 같은 목록에서 센다 (기본 오늘 → D-DAY).
    func testSolarDateInSameList() {
        let app = qaFreshApp()
        qaOpenAdd(app, title: "QA Solar")
        app.buttons["양력"].firstMatch.tap()
        sleep(1)
        qaSave(app)
        let row = qaRow(app, containing: "QA Solar")
        XCTAssertTrue(row.waitForExistence(timeout: 3))
        XCTAssertTrue(row.label.contains("D-DAY"), row.label)
        XCTAssertFalse(row.label.contains("음력"), "양력 항목인데 음력 표시: \(row.label)")
    }

    /// 제목이 비면 저장할 수 없고, 취소하면 아무것도 생기지 않는다.
    func testEmptyTitleCannotSaveAndCancelAddsNothing() {
        let app = qaFreshApp()
        app.navigationBars.buttons["디데이 추가하기"].tap()
        let save = app.buttons["저장"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 3))
        XCTAssertFalse(save.isEnabled)
        app.buttons["취소"].firstMatch.tap()
        sleep(1)
        XCTAssertEqual(qaRows(app).count, 0)
    }
}
