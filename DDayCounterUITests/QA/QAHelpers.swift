import XCTest

/// QA 테스트 공용 도구. 언어 고정 실행 · 온보딩 통과 · 목록 비우기.
extension XCTestCase {
    func qaApp(lang: String = "ko", locale: String = "ko_KR") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(\(lang))", "-AppleLocale", locale]
        return app
    }

    func qaDump(_ app: XCUIApplication, _ tag: String) {
        print("=== \(tag) ===\n" + app.debugDescription + "\n=== END \(tag) ===")
        qaShot(app, tag)
    }

    func qaShot(_ app: XCUIApplication, _ tag: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = tag; a.lifetime = .keepAlways; add(a)
    }

    /// 온보딩이 떠 있으면 '건너뛰기' / 끝 단계 버튼으로 닫는다 (한국어 · 영어 모두).
    func qaPassOnboarding(_ app: XCUIApplication) {
        let skip = app.buttons.matching(NSPredicate(format: "label IN {'건너뛰기','Skip'}")).firstMatch
        if skip.waitForExistence(timeout: 4) { skip.tap() }
        let start = app.buttons.matching(NSPredicate(format: "label IN {'시작하기','Get Started','Start'}")).firstMatch
        if start.waitForExistence(timeout: 2) { start.tap() }
    }

    /// 디데이 행 (라벨이 'D-' 또는 'D+' 를 담은 큰 버튼).
    func qaRows(_ app: XCUIApplication) -> XCUIElementQuery {
        app.cells.buttons.matching(NSPredicate(format: "label CONTAINS 'D-' OR label CONTAINS 'D+'"))
    }
}

extension XCTestCase {
    /// 켜고 · 온보딩 넘기고 · 목록을 비운 깨끗한 앱 (앞 테스트 자료에 기대지 않게).
    func qaFreshApp(lang: String = "ko", locale: String = "ko_KR") -> XCUIApplication {
        let app = qaApp(lang: lang, locale: locale)
        app.launch()
        qaPassOnboarding(app)
        // 앞 테스트가 '새 화면 미리 써 보기' 를 켜 두었으면 예전 화면으로 돌린다
        let old = app.buttons.matching(NSPredicate(format: "label IN {'예전 화면으로 돌아가기','Back to the classic view','Switch back'}")).firstMatch
        if old.waitForExistence(timeout: 1) { old.tap(); sleep(1) }
        qaClearAll(app)
        return app
    }

    func qaClearAll(_ app: XCUIApplication) {
        var guardCount = 0
        while qaRows(app).count > 0 && guardCount < 30 {
            guardCount += 1
            qaRows(app).firstMatch.swipeLeft()
            let del = app.buttons["trash"]
            if del.waitForExistence(timeout: 2) { del.tap() }
            let confirm = app.alerts.buttons.matching(NSPredicate(format: "label IN {'삭제','Delete'}")).firstMatch
            if confirm.waitForExistence(timeout: 1) { confirm.tap() }
            sleep(1)
        }
    }

    /// 메뉴(펼친 목록)에서 항목을 고른다. 안 보이면 목록을 굴려 찾는다.
    func qaPickMenuItem(_ app: XCUIApplication, opener: String, item: String, file: StaticString = #filePath, line: UInt = #line) {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", opener)).firstMatch.tap()
        XCTAssertTrue(qaFindInMenu(app, NSPredicate(format: "label == %@", item)) != nil, "메뉴에 '\(item)' 없음", file: file, line: line)
        qaFindInMenu(app, NSPredicate(format: "label == %@", item))?.tap()
        sleep(1)
    }

    /// 펼친 메뉴(화면 위에 뜬 마지막 목록)에서 항목을 찾는다. 위아래로 굴려 본다.
    func qaFindInMenu(_ app: XCUIApplication, _ pred: NSPredicate) -> XCUIElement? {
        sleep(1)
        // 펼친 메뉴 = 지금 고른 항목(체크 표시)이 들어 있는 목록
        let menu = app.collectionViews.containing(.image, identifier: "checkmark").firstMatch
        for dir in [0, 1, 1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2] {
            if dir == 1 { menu.swipeDown(velocity: .slow) }
            if dir == 2 { menu.swipeUp(velocity: .slow) }
            let t = menu.buttons.matching(pred).firstMatch
            if t.exists && t.isHittable { return t }
        }
        return nil
    }

    /// 추가 시트를 열고 제목을 적는다.
    func qaOpenAdd(_ app: XCUIApplication, title: String, addLabel: String = "디데이 추가하기") {
        app.navigationBars.buttons[addLabel].tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        field.tap()
        field.typeText(title)
        // 키보드 닫기: 시트 제목 줄을 누른다
        app.staticTexts[addLabel].firstMatch.tap()
    }

    func qaSetRepeat(_ app: XCUIApplication, _ on: Bool) {
        let sw = app.switches.matching(NSPredicate(format: "label CONTAINS '반복' OR label CONTAINS[c] 'repeat'")).firstMatch
        XCTAssertTrue(sw.waitForExistence(timeout: 3))
        let isOn = (sw.value as? String) == "1"
        if isOn != on { sw.switches.firstMatch.exists ? sw.switches.firstMatch.tap() : sw.tap() }
    }

    func qaSave(_ app: XCUIApplication, label: String = "저장") {
        let save = app.navigationBars.buttons[label].exists ? app.navigationBars.buttons[label] : app.buttons[label].firstMatch
        XCTAssertTrue(save.isEnabled, "저장 버튼이 꺼져 있음")
        save.tap()
        sleep(1)
    }

    func qaRow(_ app: XCUIApplication, containing text: String) -> XCUIElement {
        app.cells.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    func qaRelaunch(_ app: XCUIApplication) {
        app.terminate()
        app.launch()
        qaPassOnboarding(app)
    }
}
