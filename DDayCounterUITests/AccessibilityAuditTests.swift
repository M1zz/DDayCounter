import XCTest

/// 주 화면과 날짜 넣기 화면을 시스템 접근성 점검(VoiceOver 이름 · 대비 · 누를 자리 크기 · 큰 글씨 잘림)에 돌린다.
final class AccessibilityAuditTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// 예시 날짜를 채워 영어로 띄운다 (디버그 빌드의 -ScreenshotSeed — 첫 안내는 넘어간다)
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-ScreenshotSeed", "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                                // 설치한 지 얼마 안 된 것으로 보여 만족도 질문 창이 화면을 덮지 않게 한다(이 실행에서만).
                                "-leeo.engagement.installDate", "<date>2099-01-01T00:00:00Z</date>"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        return app
    }

    func testHomeScreenPassesAudit() throws {
        // 남은 일(2026-12-19): 맨 아래 'Try the New Look' 글자색이 대비 기준에 조금 모자란다. 고치면 이 줄을 지운다.
        XCTExpectFailure("맨 아래 'Try the New Look' 글자색이 대비 기준에 조금 모자란다", strict: false)
        let app = launch()
        XCTAssertTrue(app.buttons["Add a Date"].waitForExistence(timeout: 10))
        try app.performAccessibilityAudit(for: .all, systemFiltered)
    }

    func testEditorPassesAudit() throws {
        // 남은 일(2026-12-19): 취소 버튼의 강조색 글자가 대비 기준에 모자란다. 고치면 이 줄을 지운다.
        XCTExpectFailure("취소 버튼의 강조색 글자가 대비 기준에 모자란다", strict: false)
        let app = launch()
        let add = app.buttons["Add a Date"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 5))
        try app.performAccessibilityAudit(for: .all, systemFiltered)
    }

    /// 시스템이 그린 요소(Siri 소개 카드 · 단축어 버튼 · 내비게이션 바 · 양력/음력 고르는 칸)는 앱이 고칠 수 없어 거른다.
    private func systemFiltered(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        print("AUDIT \(issue.compactDescription): \(issue.element?.debugDescription ?? "-")")
        guard let element = issue.element else { return false }
        if issue.auditType == .dynamicType, ["Solar", "Lunar"].contains(element.label) { return true }
        return element.elementType == .navigationBar
            || element.identifier.contains("SiriTip")
            || element.identifier.contains("ShortcutsLink")
    }
}
