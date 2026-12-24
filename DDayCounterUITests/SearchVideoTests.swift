import XCTest

/// 미리보기 영상과 검색 결과 영상에 넣을 화면을 움직인다 — scripts/record_search_demo.sh 가 녹화하면서 부른다. 평소 시험에서는 건너뛴다.
/// 끝이 시작 화면과 같아 반복 재생이 끊겨 보이지 않는다.
@MainActor
final class SearchVideoTests: XCTestCase {
    func testKorean() throws { try play("ko", "ko_KR") }
    func testEnglish() throws { try play("en", "en_US") }

    private func play(_ language: String, _ locale: String) throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SEARCH_VIDEO"] == "1")
        let app = XCUIApplication()
        app.launchArguments = ["-ScreenshotSeed", "-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        app.launch()
        let nearest = app.cells.firstMatch
        XCTAssertTrue(nearest.waitForExistence(timeout: 10))
        let card = app.descendants(matching: .any)["DayCard"].firstMatch
        let point = { (x: Double) in app.coordinate(withNormalizedOffset: .init(dx: x, dy: 0.45)) }
        Thread.sleep(forTimeInterval: 3)

        Thread.sleep(forTimeInterval: 2.2)
        nearest.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1.8)
        let front = card.label
        point(0.5).tap()
        Thread.sleep(forTimeInterval: 3.5)
        XCTAssertNotEqual(card.label, front, "뒷면")
        point(0.85).press(forDuration: 0.05, thenDragTo: point(0.2), withVelocity: 450, thenHoldForDuration: 0)
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(card.label, front, "앞면")
        app.navigationBars.buttons.firstMatch.tap()
        Thread.sleep(forTimeInterval: 1.8)
        Thread.sleep(forTimeInterval: 1)
    }
}
