import XCTest
@testable import DDayCounter

/// 기념일별 알림 · 음력 날 고치기 · 캘린더에 넣기: 고른 날에만 부르고, 보이는 날과 저장되는 날이 같다.
final class DayReminderTests: XCTestCase {
    private let cal = Calendar.current
    private func day(_ y: Int, _ m: Int, _ d: Int, hour: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
    }

    // MARK: 알림

    func testEachDateRemindsOnItsOwnDays() {
        let memorial = DDayItem(title: "제사", date: day(2027, 3, 20), reminderDays: [14, 3])
        let birthday = DDayItem(title: "생일", date: day(2027, 3, 20))
        let silent = DDayItem(title: "조용히", date: day(2027, 3, 20), reminderDays: [])
        let plan = DayReminder.plan([memorial, birthday, silent], after: day(2027, 3, 1), minutes: 9 * 60)
        XCTAssertEqual(plan.filter { $0.item.id == memorial.id }.map(\.fire), [day(2027, 3, 6, hour: 9), day(2027, 3, 17, hour: 9)])
        XCTAssertEqual(plan.filter { $0.item.id == birthday.id }.map(\.daysBefore), [7, 0])
        XCTAssertFalse(plan.contains { $0.item.id == silent.id })
    }

    /// 예전 버전이 저장한 날(알림 필드 없음)은 하던 대로 일주일 전과 당일. 고른 값과 끈 값은 저장을 거쳐도 남는다.
    func testReminderDaysSurviveSaving() throws {
        var json = try XCTUnwrap(JSONSerialization.jsonObject(
            with: JSONEncoder().encode(DDayItem(title: "옛날", date: day(2020, 1, 1)))) as? [String: Any])
        json["reminderDays"] = nil
        let old = try JSONDecoder().decode(DDayItem.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(old.reminderDays, [7, 0])
        for days: Set<Int> in [[], [30, 1]] {
            let item = DDayItem(title: "a", date: day(2020, 1, 1), reminderDays: days)
            XCTAssertEqual(try JSONDecoder().decode(DDayItem.self, from: JSONEncoder().encode(item)).reminderDays, days)
        }
    }

    func testChoice() {
        let item = DDayItem(title: "제사", date: day(2027, 3, 20), reminderDays: [3])
        var choice = ReminderChoice(item: item, appOn: true)
        choice.toggle(14)
        XCTAssertEqual(choice.daysToSave, [14, 3])
        choice.toggle(14)
        choice.toggle(3)
        XCTAssertFalse(choice.on)                       // 마지막 하나를 빼면 꺼진다
        XCTAssertEqual(choice.daysToSave, [])
        // 앱 전체 알림이 꺼져 있을 뿐이면, 다른 것만 고치고 저장해도 고른 날을 잃지 않는다
        XCTAssertEqual(ReminderChoice(item: item, appOn: false).daysToSave, [3])
    }

    // MARK: 음력 날 고치기

    /// 고르개를 열기만 해도, 일만 바꿔도 다른 해로 옮겨 가지 않는다 (양력 1 · 2월에 드는 음력 동짓달 · 섣달).
    func testEditingKeepsTheYear() throws {
        for offset in stride(from: 0, to: 365 * 120, by: 1) {
            let date = cal.date(byAdding: .day, value: offset, to: day(1930, 1, 1))!
            let pick = LunarPick(date: date)
            XCTAssertEqual(pick, pick.settled)
            guard let back = pick.date, cal.isDate(back, inSameDayAs: date) else {
                return XCTFail("\(date) → \(pick) → \(String(describing: pick.date))")
            }
        }
        var pick = LunarPick(date: day(1963, 1, 15))
        XCTAssertEqual([pick.year, pick.month, pick.day], [1962, 12, 20])
        pick.day = 21
        XCTAssertEqual(pick.date.map(cal.startOfDay), day(1963, 1, 16))
    }

    /// 그 해에 없는 30일 · 윤달을 고르면, 보이는 날이 저장되는 날로 맞춰진다.
    func testSettledPickIsTheSavedDay() throws {
        for year in 1950...2050 {
            for month in 1...12 {
                for leap in [false, true] {
                    var pick = LunarPick(date: day(2000, 6, 1))
                    (pick.year, pick.month, pick.day, pick.isLeap) = (year, month, 30, leap)
                    pick = pick.settled
                    XCTAssertEqual(LunarPick(date: try XCTUnwrap(pick.date)), pick)
                }
            }
        }
    }

    /// 해를 묻지 않는 첫 안내 · 가족 링크에서도 30일은 30일로, 윤달은 윤달로 남는다.
    func testAnchorKeepsTheLunarDay() throws {
        for year in 2024...2040 {
            for month in 1...12 {
                let c = KoreanLunar.components(from: try XCTUnwrap(KoreanLunar.anchor(month: month, day: 30, isLeap: false, from: year)))
                XCTAssertEqual([c.month, c.day], [month, 30])
            }
        }
        let leap = KoreanLunar.components(from: try XCTUnwrap(KoreanLunar.anchor(month: 4, day: 18, isLeap: true, from: 2026)))
        XCTAssertTrue(leap.month == 4 && leap.day == 18 && leap.isLeap)
    }

    // MARK: 캘린더에 넣기

    func testCalendarGetsTheLunarDayEveryYear() throws {
        let mom = DDayItem(title: "엄마 생신", date: try XCTUnwrap(KoreanLunar.anchor(month: 11, day: 3, isLeap: false, from: 1962)),
                           repeatsYearly: true, isLunar: true)
        let days = CalendarExport.days(mom, from: day(2026, 12, 23))
        XCTAssertEqual(days.count, 10)
        XCTAssertEqual(days, days.sorted())
        XCTAssertEqual(Set(days).count, 10)
        for d in days {
            let c = KoreanLunar.components(from: d)
            XCTAssertEqual([c.month, c.day], [11, 3])
        }
    }

    // MARK: 기본은 D-, D+ 는 고른 날만

    /// 표시 없이 저장된 옛 데이터를 읽은 것처럼
    private func readOld(_ item: DDayItem) throws -> DDayItem {
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(item)) as? [String: Any])
        json["yearlyChosen"] = nil
        return try JSONDecoder().decode(DDayItem.self, from: JSONSerialization.data(withJSONObject: json))
    }

    func testOldDatesMoveToTheNextYear() throws {
        let past = day(2026, 12, 20), today = day(2026, 12, 24)
        // 음력은 이름이 무엇이든, 양력은 생일 · 기념일
        for (title, isLunar) in [("엄마", true), ("할머니 기일", true), ("엄마 생일", false), ("결혼기념일", false), ("Mom's Birthday", false)] {
            let read = try readOld(DDayItem(title: title, date: past, isLunar: isLunar))
            XCTAssertTrue(read.countText(reference: today).hasPrefix("D-3"), title)
        }
        for title in ["수능", "적금 만기일", "아기 100일 기념일", "100-Day Anniversary"] {
            XCTAssertEqual(try readOld(DDayItem(title: title, date: past)).countText(reference: today), "D+4", title)
        }
        XCTAssertFalse(try readOld(DDayItem(title: "우리 기념일", date: past, style: .cumulative)).repeatsYearly)
    }

    /// D+ 를 고른 날은 다시 읽어도 D+ 다. 옛 데이터를 옮긴 뒤에 골라도 같다.
    func testChosenCountUpStays() throws {
        let past = day(2026, 12, 20), today = day(2026, 12, 24)
        var item = try readOld(DDayItem(title: "엄마 생신", date: past, isLunar: true))
        XCTAssertTrue(item.repeatsYearly)
        item.repeatsYearly = false
        let read = try JSONDecoder().decode(DDayItem.self, from: JSONEncoder().encode(item))
        XCTAssertEqual(read.countText(reference: today), "D+4")
    }

    // MARK: 카드 뒷면

    func testCardBackListsWhatComesNext() throws {
        let today = day(2026, 12, 24)
        // 매년 음력: 해마다 다른 양력 날짜, 첫해부터 몇 번째인지
        let dad = DDayItem(title: "아빠 생신", date: try XCTUnwrap(KoreanLunar.anchor(month: 2, day: 14, isLeap: false, from: 1959)),
                           repeatsYearly: true, isLunar: true)
        let yearly = DayCard(item: dad, today: today)
        XCTAssertEqual(yearly.coming.count, 5)
        XCTAssertEqual(Set(yearly.coming.map(\.day)).count, 5)
        XCTAssertTrue(yearly.coming[0].name.contains("2027") && yearly.coming[0].name.contains("68"))
        XCTAssertNotNil(yearly.since)
        // 며칠째: 첫날이 1일째라 100일째는 99일 뒤
        let met = DayCard(item: DDayItem(title: "만난 날", date: today, style: .cumulative), today: today)
        XCTAssertTrue(met.coming[0].name.contains("100"))
        XCTAssertTrue(met.coming[0].day.contains("2027") && met.coming[0].day.contains("2"))
        XCTAssertEqual(met.coming[0].day, DayCard(item: DDayItem(title: "a", date: day(2026, 12, 23)), today: today).coming[0].day)
        // 한 번뿐인 날: 남은 고비만, 당일이 내일이면 없다
        XCTAssertEqual(DayCard(item: DDayItem(title: "수능", date: day(2027, 1, 3)), today: today).coming.map(\.name), ["D-7", "D-3", "D-1"])
        XCTAssertTrue(DayCard(item: DDayItem(title: "수능", date: day(2026, 12, 25)), today: today).coming.isEmpty)
    }
}
