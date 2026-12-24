//
//  DDayIntents.swift
//  DDayCounter
//
//  Siri · 단축어 — 앱을 열지 않고 답한다.
//  "음력 계산기에서 엄마 생신 며칠 남았어" → 남은 일수(Int)
//  "음력 계산기 오늘 음력 며칠이야" → "음력 10월 18일"(String)
//  "음력 계산기에서 음력으로 바꿔줘" → 날짜를 받아 음력 글(String)
//  "음력 계산기에서 음력 날짜 양력으로 바꿔줘" → 음력 월 · 일을 받아 양력 날짜(Date)
//

import AppIntents
import CoreSpotlight
import Foundation

// MARK: - 음력 글

/// Siri 대답 · 돌려주는 값에 쓰는 음력 날짜 글. 화면의 KoreanLunar.lunarString 과 같은 계산, 말만 기기 언어로.
enum LunarText {
    static func of(_ date: Date) -> String {
        let c = KoreanLunar.components(from: date)
        return of(month: c.month, day: c.day, isLeap: c.isLeap)
    }

    static func of(month: Int, day: Int, isLeap: Bool) -> String {
        isLeap
            ? String(localized: "Lunar leap \(month)/\(day)", comment: "Lunar date in a leap month, e.g. 음력 윤4월 18일")
            : String(localized: "Lunar \(month)/\(day)", comment: "Lunar date, e.g. 음력 10월 18일")
    }
}

// MARK: - 디데이 며칠 남았나

struct DaysUntilIntent: AppIntent {
    static let title: LocalizedStringResource = "Days Until a D-Day"
    static let description = IntentDescription("Tells how many days are left until a D-day, including lunar birthdays.")

    @Parameter(title: "D-Day", requestValueDialog: IntentDialog("Which D-day?"))
    var dday: DDayEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Days until \(\.$dday)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        // 고른 뒤에 날이 바뀌었을 수 있으니 저장소에서 지금 값으로 다시 센다
        guard let item = DDayStore.loadItemsForWidget().first(where: { $0.id == dday.id }) else {
            throw DDayIntentError.notFound
        }
        // 며칠째는 해마다 넘어가지 않고 첫날부터 센다
        let cal = Calendar.current
        let days = item.style == .cumulative
            ? cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: item.date)).day ?? 0
            : item.dayDifference()
        let when = item.effectiveDate().formatted(.dateTime.month().day().weekday(.wide))
        let fullWhen = item.isLunar ? "\(when), \(LunarText.of(item.effectiveDate()))" : when
        let title = item.title

        let dialog: IntentDialog
        if item.style == .cumulative {
            // 누적일: 시작일이 1일째 (화면 countText 와 같은 셈)
            let count = 1 - days
            dialog = IntentDialog("Today is day \(count) of \(title).")
        } else if days > 0 {
            dialog = IntentDialog("\(title) is \(days) days away, on \(fullWhen).")
        } else if days == 0 {
            dialog = IntentDialog("\(title) is today.")
        } else {
            dialog = IntentDialog("\(title) was \(-days) days ago.")
        }
        return .result(value: days, dialog: dialog)
    }
}

// MARK: - 오늘 음력

struct TodayLunarDateIntent: AppIntent {
    static let title: LocalizedStringResource = "Today's Lunar Date"
    static let description = IntentDescription("Tells today's date on the Korean lunar calendar.")

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let text = LunarText.of(Date())
        return .result(value: text, dialog: IntentDialog("Today is \(text)."))
    }
}

// MARK: - 양력 → 음력

struct SolarToLunarIntent: AppIntent {
    static let title: LocalizedStringResource = "Convert to Lunar Date"
    static let description = IntentDescription("Converts a date to the Korean lunar calendar.")

    @Parameter(title: "Date", requestValueDialog: IntentDialog("Which date?"))
    var date: Date

    static var parameterSummary: some ParameterSummary {
        Summary("Convert \(\.$date) to lunar")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let text = LunarText.of(date)
        let day = date.formatted(.dateTime.year().month().day())
        return .result(value: text, dialog: IntentDialog("\(day) is \(text)."))
    }
}

// MARK: - 음력 → 양력

struct LunarToSolarIntent: AppIntent {
    static let title: LocalizedStringResource = "Convert Lunar Date"
    static let description = IntentDescription("Finds the solar date of a lunar month and day. Leave the year empty for the next one to come.")

    @Parameter(title: "Lunar Month", inclusiveRange: (1, 12),
               requestValueDialog: IntentDialog("Which lunar month?"))
    var month: Int

    @Parameter(title: "Lunar Day", inclusiveRange: (1, 30),
               requestValueDialog: IntentDialog("Which day?"))
    var day: Int

    @Parameter(title: "Leap Month", default: false)
    var isLeap: Bool

    @Parameter(title: "Year")
    var year: Int?

    static var parameterSummary: some ParameterSummary {
        Summary("Convert lunar \(\.$month)/\(\.$day) to solar") {
            \.$isLeap
            \.$year
        }
    }

    func perform() async throws -> some IntentResult & ReturnsValue<Date> & ProvidesDialog {
        guard (1...12).contains(month), (1...30).contains(day) else { throw DDayIntentError.invalidLunarDate }
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let found: Date?
        if let year {
            found = KoreanLunar.occurrence(month: month, day: day, isLeap: isLeap, inGregorianYear: year)
        } else {
            // 음력 11 · 12월은 양력 다음 해 초에 오므로 작년부터 보고 오늘 이후 가장 가까운 날
            let thisYear = cal.component(.year, from: today)
            found = (thisYear - 1...thisYear + 1)
                .compactMap { KoreanLunar.occurrence(month: month, day: day, isLeap: isLeap, inGregorianYear: $0) }
                .filter { $0 >= today }
                .min()
        }
        guard let found else { throw DDayIntentError.invalidLunarDate }
        let lunar = LunarText.of(month: month, day: day, isLeap: isLeap)
        let solar = found.formatted(.dateTime.year().month().day().weekday(.wide))
        return .result(value: found, dialog: IntentDialog("\(lunar) falls on \(solar)."))
    }
}

// MARK: - Spotlight

/// 디데이를 Siri · Spotlight 색인에 맞춘다 (iOS 18+). 지운 디데이가 남지 않게 통째로 다시 넣는다.
enum DDaySpotlight {
    static func reindex(_ items: [DDayItem]) async {
        guard #available(iOS 18.0, *) else { return }
        let index = CSSearchableIndex.default()
        try? await index.deleteAppEntities(ofType: DDayEntity.self)
        try? await index.indexAppEntities(items.map { DDayEntity($0) })
    }
}

enum DDayIntentError: Error, CustomLocalizedStringResourceConvertible {
    case notFound
    case invalidLunarDate

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .notFound: "Couldn't find that D-day. Check it in the app."
        case .invalidLunarDate: "That lunar date doesn't exist."
        }
    }
}

// MARK: - Siri 문구

struct DDayShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: DaysUntilIntent(),
            phrases: [
                "How many days until \(\.$dday) in \(.applicationName)",
                "Check \(\.$dday) in \(.applicationName)",
                "\(.applicationName) days until \(\.$dday)",
                "How many days are left in \(.applicationName)"
            ],
            shortTitle: "Days Until",
            systemImageName: "calendar.badge.clock"
        )
        AppShortcut(
            intent: TodayLunarDateIntent(),
            phrases: [
                "What's today's lunar date in \(.applicationName)",
                "Today's lunar date in \(.applicationName)"
            ],
            shortTitle: "Today's Lunar Date",
            systemImageName: "moon"
        )
        AppShortcut(
            intent: SolarToLunarIntent(),
            phrases: [
                "Convert a date to lunar in \(.applicationName)",
                "Find the lunar date with \(.applicationName)"
            ],
            shortTitle: "To Lunar",
            systemImageName: "moon.circle"
        )
        AppShortcut(
            intent: LunarToSolarIntent(),
            phrases: [
                "Convert a lunar date in \(.applicationName)",
                "Find a lunar date on the calendar with \(.applicationName)"
            ],
            shortTitle: "From Lunar",
            systemImageName: "sun.max.circle"
        )
    }
}
