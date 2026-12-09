//
//  LunarCalendar.swift
//  DDayCounter
//
//  음력(한국 음력 = 중국력) 변환 헬퍼 (앱 / 위젯 공용)
//  iOS의 Calendar(identifier: .chinese)를 이용해 양력 ↔ 음력을 변환합니다.
//

import Foundation

/// 전역 달력 모드 (앱 시작 시 사용자가 선택)
enum CalendarMode: String, Codable, CaseIterable, Identifiable {
    case solar   // 양력
    case lunar   // 음력

    var id: String { rawValue }

    var isLunar: Bool { self == .lunar }
}

/// 한국 음력(중국력) 변환 유틸리티
enum KoreanLunar {

    /// 중국력(음력) 캘린더. 만들 때마다 비싸므로(목록 정렬 한 번에 수천 번 불린다) 한 번만 만든다.
    private static let chinese = Calendar(identifier: .chinese)

    /// 양력 날짜의 음력 구성 요소 (월/일/윤달 여부)
    static func components(from date: Date) -> (month: Int, day: Int, isLeap: Bool) {
        let comps = chinese.dateComponents([.month, .day], from: date)
        return (comps.month ?? 0, comps.day ?? 0, comps.isLeapMonth ?? false)
    }

    /// 특정 양력 연도에서 주어진 음력 월/일에 해당하는 양력 날짜를 계산
    static func solarDate(lunarMonth month: Int,
                          lunarDay day: Int,
                          isLeap: Bool,
                          gregorianYear year: Int) -> Date? {
        let gregorian = Calendar(identifier: .gregorian)
        // 해당 양력 연도의 중간 지점에서 중국력 연/사이클 값을 얻는다 (설 이후를 보장)
        guard let midYear = gregorian.date(from: DateComponents(year: year, month: 7, day: 1)) else {
            return nil
        }
        let era = chinese.component(.era, from: midYear)
        let cyclicYear = chinese.component(.year, from: midYear)

        var lunar = DateComponents()
        lunar.era = era
        lunar.year = cyclicYear
        lunar.month = month
        lunar.day = day
        lunar.isLeapMonth = isLeap
        return chinese.date(from: lunar)
    }

    /// 주어진 양력 연도에서 음력 월/일의 "실제" 발생일을 계산.
    /// 윤달이 없는 해나 해당 일이 존재하지 않는 달(29일)까지 안전하게 보정한다.
    static func occurrence(month: Int,
                           day: Int,
                           isLeap: Bool,
                           inGregorianYear year: Int) -> Date? {
        let leapOptions = isLeap ? [true, false] : [false]
        for leap in leapOptions {
            // 요청한 day부터 시작해, 그 달에 해당 일이 없으면(예: 30일인데 29일까지만 있는 달)
            // 한 칸씩 내려가며 존재하는 가장 가까운 일자로 보정한다. (day 1~28은 첫 시도에서 바로 매칭)
            for candidateDay in stride(from: day, through: 1, by: -1) {
                if let date = solarDate(lunarMonth: month, lunarDay: candidateDay,
                                        isLeap: leap, gregorianYear: year) {
                    let check = components(from: date)
                    if check.month == month && check.day == candidateDay {
                        return date
                    }
                }
            }
        }
        return nil
    }

    /// 해당 양력 연도에 주어진 음력 월의 윤달이 존재하는지 여부
    static func leapMonthExists(month: Int, gregorianYear year: Int) -> Bool {
        guard let d = solarDate(lunarMonth: month, lunarDay: 1, isLeap: true, gregorianYear: year) else {
            return false
        }
        let c = components(from: d)
        return c.month == month && c.isLeap
    }

    /// 양력 날짜를 "음력 O월 O일" 형태의 문자열로 변환 (윤달이면 "음력 윤O월 O일", 영어는 "Lunar 11/3")
    static func lunarString(from date: Date) -> String {
        let c = components(from: date)
        return c.isLeap
            ? String(localized: "Lunar leap \(c.month)/\(c.day)", comment: "Lunar date in a leap month, e.g. 음력 윤4월 18일")
            : String(localized: "Lunar \(c.month)/\(c.day)", comment: "Lunar date, e.g. 음력 10월 18일")
    }
}

/// 화면 말의 언어. 앱에 있는 말은 한국어 · 영어 둘이라, 한국어 기기가 아니면 영어로 뜬다.
/// 한국어 날짜 꼴은 예전 그대로 두고, 영어만 그 지역 순서(템플릿)로 쓴다.
enum AppLocale {
    static var isKorean: Bool { Bundle.main.preferredLocalizations.first == "ko" }

    /// 날짜 고르개 · 날짜 글에 쓰는 로케일 (영어는 기기 지역의 영어 — 미국이면 en_US)
    static var locale: Locale {
        isKorean ? Locale(identifier: "ko_KR")
                 : Locale(identifier: "en_\(Locale.current.region?.identifier ?? "US")")
    }

    /// 한국어는 `ko` 꼴 그대로, 영어는 `en` 템플릿 (예: "yMMMdEEE" → "Thu, Nov 19, 2026")
    static func string(_ date: Date, ko: String, en template: String) -> String {
        let f = DateFormatter()
        f.locale = locale
        if isKorean { f.dateFormat = ko } else { f.setLocalizedDateFormatFromTemplate(template) }
        return f.string(from: date)
    }

    /// 몇 번째 (한국어 "65번째", 영어 "65th")
    static func ordinal(_ n: Int) -> String {
        if isKorean { return "\(n)번째" }
        let f = NumberFormatter()
        f.locale = locale
        f.numberStyle = .ordinal
        return f.string(from: NSNumber(value: n)) ?? "\(n)"
    }
}
