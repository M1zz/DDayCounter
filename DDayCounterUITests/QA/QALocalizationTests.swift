import XCTest

/// 지정 언어로 켜서 주요 화면을 돌며 ① 다른 언어 글자 ② 번역 키 그대로 ③ 죽음 을 잡는다.
/// 문구 대신 자리 · 종류 · 아이콘 식별자로 찾는다. 앱을 지운 직후에 돌려야 온보딩까지 본다.
final class QALocalizationTests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    var found: [String] = []

    func scan(_ app: XCUIApplication, _ screen: String, hangulIsWrong: Bool) {
        sleep(1)
        XCTAssertEqual(app.state, .runningForeground, "\(screen) 에서 앱이 꺼짐")
        qaShot(app, "L10N-\(screen)")
        let labels = app.descendants(matching: .any).allElementsBoundByIndex.compactMap { e -> String? in
            let l = e.label; return l.isEmpty ? nil : l
        }
        let keyLike = try! NSRegularExpression(pattern: "^[a-z][a-zA-Z0-9]*([._][a-zA-Z0-9]+){1,}$")
        for l in Set(labels) {
            if l.hasPrefix("QA ") || l.contains("QA L10N") { continue } // 테스트가 넣은 제목
            if hangulIsWrong && l.range(of: "\\p{Hangul}", options: .regularExpression) != nil {
                found.append("[\(screen)] 한글: \(l)")
            }
            if keyLike.firstMatch(in: l, range: NSRange(l.startIndex..., in: l)) != nil,
               !["info.circle", "pin.fill", "calendar.badge.clock"].contains(l) {
                found.append("[\(screen)] 키 그대로: \(l)")
            }
        }
        print("L10N-LABELS[\(screen)]: " + Set(labels).sorted().joined(separator: " ¦ "))
    }

    func walk(lang: String, locale: String, hangulIsWrong: Bool) {
        let app = qaApp(lang: lang, locale: locale)
        app.launch()
        sleep(2)
        // 온보딩: 1단계 → 두 번째 큰 버튼(음력) → 2단계 맨 아래 버튼(저장하고 계속) → 3단계 맨 아래 버튼(시작)
        func lowestButton() -> XCUIElement? {
            app.scrollViews.buttons.allElementsBoundByIndex.filter { $0.isHittable }.max { $0.frame.minY < $1.frame.minY }
        }
        if app.scrollViews.buttons.count >= 2 {
            scan(app, "onboarding1", hangulIsWrong: hangulIsWrong)
            lowestButton()?.tap(); sleep(1)           // 음력 (아래쪽 카드)
            scan(app, "onboarding2", hangulIsWrong: hangulIsWrong)
            lowestButton()?.tap(); sleep(2)           // 저장하고 계속
            scan(app, "onboarding3", hangulIsWrong: hangulIsWrong)
            lowestButton()?.tap(); sleep(2)           // 시작하기
        }
        let old = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'classic' OR label CONTAINS '예전'")).firstMatch
        if old.exists { old.tap(); sleep(1) }
        scan(app, "main", hangulIsWrong: hangulIsWrong)

        // 추가 시트 (+ 아이콘)
        app.navigationBars.buttons.matching(identifier: "plus").firstMatch.tap(); sleep(2)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Lunar' OR label == '음력'")).firstMatch.tap(); sleep(1)
        scan(app, "add-top", hangulIsWrong: hangulIsWrong)
        app.swipeUp(); sleep(1)
        scan(app, "add-bottom", hangulIsWrong: hangulIsWrong)
        app.swipeDown(); sleep(1)
        app.navigationBars.buttons.allElementsBoundByIndex.filter { $0.isHittable }.min { $0.frame.minX < $1.frame.minX }?.tap(); sleep(1)
        if app.sheets.buttons.firstMatch.exists { app.sheets.buttons.firstMatch.tap() }

        // 목록 행을 눌러 편집 화면
        let row = qaRows(app).firstMatch
        if row.waitForExistence(timeout: 2) {
            row.tap(); sleep(2)
            scan(app, "edit", hangulIsWrong: hangulIsWrong)
            app.navigationBars.buttons.allElementsBoundByIndex.filter { $0.isHittable }.min { $0.frame.minX < $1.frame.minX }?.tap(); sleep(1)
        }

        // 지원 화면 → 단축어(3번째 줄) · 백업(6번째 줄)
        app.buttons["info.circle"].firstMatch.tap(); sleep(2)
        scan(app, "support", hangulIsWrong: hangulIsWrong)
        for (idx, name) in [(2, "shortcuts"), (5, "backup")] {
            let cells = app.cells.allElementsBoundByIndex.filter { $0.isHittable }.sorted { $0.frame.minY < $1.frame.minY }
            guard idx < cells.count else { found.append("[support] \(idx)번째 줄 없음"); continue }
            cells[idx].tap(); sleep(2)
            scan(app, "support-\(name)", hangulIsWrong: hangulIsWrong)
            let back = app.navigationBars.buttons.allElementsBoundByIndex.filter { $0.isHittable }.min { $0.frame.minX < $1.frame.minX }
            back?.tap(); sleep(2)
        }
        if !found.isEmpty { XCTFail("\(lang) 번역 문제 \(found.count)건:\n" + found.joined(separator: "\n")) }
        print("L10N-FOUND \(lang): \(found.count)\n" + found.joined(separator: "\n"))
    }

    func testEnglishUS() { walk(lang: "en-US", locale: "en_US", hangulIsWrong: true) }
    func testKorean() { walk(lang: "ko", locale: "ko_KR", hangulIsWrong: false) }
}
