import XCTest
@testable import DDayCounter

/// 링크로 보내는 음력 생일: 링크가 날을 그대로 나르고, 이상한 링크는 거르며, 앱은 같은 날을 두 번 넣지 않는다.
final class ClipDayTests: XCTestCase {

    func testLinkCarriesTheLunarDay() throws {
        let day = try XCTUnwrap(ClipDay(title: "엄마 생신 & 축하", month: 11, day: 3, isLeap: false))
        XCTAssertEqual(day.url.host, "appclip.apple.com")
        XCTAssertEqual(URLComponents(url: day.url, resolvingAgainstBaseURL: false)?
            .queryItems?.first { $0.name == "p" }?.value, "com.leeo.DDayCounter.Clip")
        XCTAssertEqual(ClipDay(url: day.url), day)
        let leap = try XCTUnwrap(ClipDay(title: "할머니", month: 4, day: 18, isLeap: true))
        XCTAssertEqual(ClipDay(url: leap.url), leap)
    }

    /// 앱의 음력 디데이 → 링크 → 받은 쪽의 디데이: 음력 날과 다음 돌아오는 날이 같다.
    func testItemRoundTrip() throws {
        let date = try XCTUnwrap(KoreanLunar.occurrence(month: 11, day: 3, isLeap: false, inGregorianYear: 1962))
        let mom = DDayItem(title: "엄마 생신", date: date, repeatsYearly: true, isLunar: true)
        let sent = try XCTUnwrap(ClipDay(item: mom))
        let received = try XCTUnwrap(ClipDay(url: sent.url)?.item())
        XCTAssertEqual(received.title, mom.title)
        XCTAssertTrue(received.isLunar && received.repeatsYearly)
        XCTAssertEqual(Calendar.current.startOfDay(for: received.effectiveDate()),
                       Calendar.current.startOfDay(for: mom.effectiveDate()))
        // 양력 날 · 한 번뿐인 날은 보내지 않는다.
        XCTAssertNil(ClipDay(item: DDayItem(title: "수능", date: Date(), repeatsYearly: true)))
        XCTAssertNil(ClipDay(item: DDayItem(title: "제사", date: date, isLunar: true)))
    }

    func testTurnsAwayOddLinks() {
        let base = "https://appclip.apple.com/id?p=com.leeo.DDayCounter.Clip"
        XCTAssertNil(ClipDay(url: URL(string: "https://example.com/id?t=a&m=1&d=1")))
        XCTAssertNil(ClipDay(url: URL(string: base + "&m=1&d=1")))                 // 이름 없음
        XCTAssertNil(ClipDay(url: URL(string: base + "&t=%20%0A&m=1&d=1")))        // 빈 이름
        XCTAssertNil(ClipDay(url: URL(string: base + "&t=a&m=13&d=1")))
        XCTAssertNil(ClipDay(url: URL(string: base + "&t=a&m=1&d=31")))
        XCTAssertNil(ClipDay(url: URL(string: base + "&t=a&m=0&d=1")))
        XCTAssertNil(ClipDay(url: URL(string: base + "&t=a&m=-1&d=1")))
        XCTAssertNil(ClipDay(url: URL(string: base + "&t=a&m=1&d=1&l=yes")))
        XCTAssertNil(ClipDay(url: URL(string: base + "&t=" + String(repeating: "a", count: 61) + "&m=1&d=1")))
        let long = ClipDay(url: URL(string: base + "&t=" + String(repeating: "a", count: 40) + "&m=1&d=1"))
        XCTAssertEqual(long?.title.count, ClipDay.maxTitleLength)
        XCTAssertEqual(ClipDay(url: URL(string: base + "&t=a%0Ab&m=1&d=1"))?.title, "ab")
    }

    @MainActor
    func testKeepAddsOnce() throws {
        let store = DDayStore.shared
        let before = store.items
        defer { store.items = before }
        let day = try XCTUnwrap(ClipDay(title: "시험용 \(UUID().uuidString.prefix(6))", month: 2, day: 14, isLeap: false))
        store.keep(day)
        store.keep(day)
        XCTAssertEqual(store.items.count, before.count + 1)
    }
}
