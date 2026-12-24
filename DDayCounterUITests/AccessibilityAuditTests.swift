import XCTest

/// 주 화면과 날짜 넣기 화면을 접근성 점검에 돌린다.
@MainActor
final class AccessibilityAuditTests: XCTestCase {
    private let audit = ScreenAudit(launch: { extra in
        let app = XCUIApplication()
        app.launchArguments = ["-ScreenshotSeed"]
            // 설치한 지 얼마 안 된 것으로 보여 만족도 질문 창이 화면을 덮지 않게 한다(이 실행에서만).
            + ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-leeo.engagement.installDate", "<date>2099-01-01T00:00:00Z</date>"] + extra
        app.launch()
        return app
    })

    func testHomeScreenPassesAudit() throws {
        try audit.run("목록") { app in
            XCTAssertTrue(app.buttons["Add a Date"].firstMatch.waitForExistence(timeout: 15))
        }
    }

    func testEditorPassesAudit() throws {
        try audit.run("날짜 넣기") { app in
            XCTAssertTrue(app.buttons["Add a Date"].firstMatch.waitForExistence(timeout: 15))
            app.buttons["Add a Date"].firstMatch.tap()
            XCTAssertTrue(app.buttons["Save"].firstMatch.waitForExistence(timeout: 15))
        }
    }
}

/// 시스템 접근성 점검을 화면 하나에 돌린다. 걸린 것은 모두 모아 한 번에 알린다.
/// "글자가 끝까지 커지지 않는다" 는 글자가 커지며 화면 밖으로 밀려나도 걸리므로, 가장 큰 글씨로 다시 띄워 실제로 커지는지 재서 가린다.
@MainActor
struct ScreenAudit {
    let launch: ([String]) -> XCUIApplication
    /// 옆으로 넘기는 칩이 화면 끝에서 잘려 걸리는 것을 거를 폭
    var clippedEdge: CGFloat = 0

    /// 조절 막대 위에서는 쓸어도 화면이 넘어가지 않으므로 왼쪽 가장자리를 끈다.
    private func drag(_ app: XCUIApplication, from: CGFloat, to: CGFloat) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: from))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: to)))
    }

    func run(_ name: String, open: (XCUIApplication) -> Void) throws {
        let app = launch([])
        open(app)
        let screen = app.windows.firstMatch.frame
        let bars = [app.navigationBars.firstMatch, app.tabBars.firstMatch, app.searchFields.firstMatch].filter(\.exists).map(\.frame)
        // 카드는 보낼 그림 그대로라 글자가 커지지 않는다(큰 글씨에서는 날짜가 카드 아래에 글자로 나온다). 대비는 그대로 본다.
        let card = app.descendants(matching: .any)["DayCard"].firstMatch
        let picture = card.exists ? card.frame : .null
        var found: [String] = [], suspects: [String: CGFloat] = [:]
        try app.performAccessibilityAudit { issue in
            // 가리키는 요소가 없는 대비 · 잘림은 시스템 막대 뒤로 비친 글자라 고칠 자리가 없다.
            guard let element = issue.element else {
                if issue.auditType != .contrast, issue.auditType != .textClipped { found.append("\(issue.compactDescription) — ?") }
                return true
            }
            let frame = element.frame
            if [.dynamicType, .textClipped].contains(issue.auditType), picture.contains(frame) { return true }
            // 막대와 그 안 · 뒤의 것, 꺼진 단추, Siri 소개와 단축어 단추는 시스템이 그린다.
            if bars.contains(where: { $0.intersects(frame) }) || !element.isEnabled
                || element.identifier.contains("SiriTip") || element.identifier.contains("ShortcutsLink") { return true }
            if issue.auditType == .contrast,
               !screen.insetBy(dx: clippedEdge, dy: 0).contains(frame), clippedEdge > 0 || !screen.contains(frame) { return true }
            // 빈 입력 칸의 안내 글은 시스템이 폭에 맞춰 줄여 끝까지 보여 준다.
            if issue.auditType == .textClipped, element.elementType == .textField { return true }
            if issue.auditType == .dynamicType, !element.label.isEmpty {
                suspects[element.label] = frame.height
            } else {
                found.append("\(issue.compactDescription) — '\(element.label)' \(frame)")
            }
            return true
        }
        app.terminate()

        if !suspects.isEmpty {
            let big = launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
            open(big)
            for (label, height) in suspects {
                let match = big.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
                for _ in 0..<15 where !match.exists { drag(big, from: 0.85, to: 0.3) }
                for _ in 0..<15 where !match.exists { drag(big, from: 0.3, to: 0.85) }
                if !match.exists { found.append("가장 큰 글씨에서 찾지 못함 — '\(label)'") }
                else if match.frame.height < height * 1.4 { found.append("커지지 않음 — '\(label)' \(height) → \(match.frame.height)") }
            }
            big.terminate()
        }
        XCTAssertTrue(found.isEmpty, "\(name)\n" + found.joined(separator: "\n"))
    }
}
