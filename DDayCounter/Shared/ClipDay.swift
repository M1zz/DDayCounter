//
//  ClipDay.swift
//  DDayCounter · DDayCounterClip
//
//  링크로 보내는 음력 생일 — 가족이 링크를 누르면 앱 없이 올해 그날까지 남은 날을 본다.
//  링크는 Apple 이 앱 클립마다 주는 기본 주소다. 앱이 깔려 있으면 앱이, 없으면 앱 클립이 열린다.
//  링크에는 이름과 음력 월 · 일 · 윤달만 든다. 양력 날짜는 받는 폰이 그해 음력 표로 다시 센다.
//

import Foundation

struct ClipDay: Equatable {
    let title: String
    let month: Int
    let day: Int
    let isLeap: Bool

    static let maxTitleLength = 30
    private static let handoffKey = "clipDay"

    init?(title: String, month: Int, day: Int, isLeap: Bool) {
        let clean = String(title.unicodeScalars.filter { !CharacterSet.controlCharacters.union(.newlines).contains($0) })
            .trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty, (1...12).contains(month), (1...30).contains(day) else { return nil }
        self.title = String(clean.prefix(Self.maxTitleLength))
        self.month = month
        self.day = day
        self.isLeap = isLeap
    }

    /// 매년 돌아오는 음력 날만 보낸다.
    init?(item: DDayItem) {
        guard item.isLunar, item.repeatsYearly else { return nil }
        let lunar = KoreanLunar.components(from: item.date)
        self.init(title: item.title, month: lunar.month, day: lunar.day, isLeap: lunar.isLeap)
    }

    // MARK: 링크

    /// 주소 이름(t · m · d · l)은 바꾸지 않는다. 숫자가 아니거나 범위를 벗어나면, 이름이 너무 길면 nil.
    init?(url: URL?) {
        guard let url, url.host == "appclip.apple.com",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        func number(_ name: String) -> Int? {
            guard let text = value(name), (1...2).contains(text.count), text.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
            return Int(text)
        }
        guard let title = value("t"), title.count <= Self.maxTitleLength * 2,
              let month = number("m"), let day = number("d") else { return nil }
        let leap = value("l")
        guard leap == nil || leap == "0" || leap == "1" else { return nil }
        self.init(title: title, month: month, day: day, isLeap: leap == "1")
    }

    var url: URL {
        var parts = URLComponents(string: "https://appclip.apple.com/id")!
        parts.queryItems = [
            URLQueryItem(name: "p", value: "com.leeo.DDayCounter.Clip"),
            URLQueryItem(name: "t", value: title),
            URLQueryItem(name: "m", value: String(month)),
            URLQueryItem(name: "d", value: String(day)),
            URLQueryItem(name: "l", value: isLeap ? "1" : "0"),
        ]
        return parts.url!
    }

    /// 앱이 간직할 디데이 — 매년 음력으로. 그날의 기준 날짜는 올해 그 음력 날이다.
    func item(reference: Date = Date()) -> DDayItem? {
        let year = Calendar.current.component(.year, from: reference)
        guard let date = (year...year + 2).lazy.compactMap({
            KoreanLunar.occurrence(month: month, day: day, isLeap: isLeap, inGregorianYear: $0)
        }).first else { return nil }
        return DDayItem(title: title, date: date, colorHex: "#FF6B6B", symbol: "🎂", repeatsYearly: true, isLunar: true)
    }

    // MARK: 앱 클립 → 앱

    /// 앱 클립이 담아 둔다 — 앱을 받아 처음 열면 이 날이 목록에 들어가고 알림이 잡힌다.
    func keepForApp() {
        UserDefaults(suiteName: AppGroup.identifier)?.set(url.absoluteString, forKey: Self.handoffKey)
    }

    static func takeFromClip() -> ClipDay? {
        guard let defaults = UserDefaults(suiteName: AppGroup.identifier),
              let text = defaults.string(forKey: handoffKey) else { return nil }
        defaults.removeObject(forKey: handoffKey)
        return ClipDay(url: URL(string: text))
    }
}
