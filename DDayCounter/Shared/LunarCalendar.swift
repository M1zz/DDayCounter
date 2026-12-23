//
//  LunarCalendar.swift
//  DDayCounter
//
//  한국 음력 변환 헬퍼 (앱 / 위젯 공용). 양력 ↔ 음력을 한국 음력 표로 바꾼다.
//

import Foundation

/// 전역 달력 모드 (앱 시작 시 사용자가 선택)
enum CalendarMode: String, Codable, CaseIterable, Identifiable {
    case solar   // 양력
    case lunar   // 음력

    var id: String { rawValue }

    var isLunar: Bool { self == .lunar }
}

/// 한국 음력 변환 유틸리티
///
/// 한국 음력은 서울 기준으로 초하루를 정해서, 중국력과 하루 어긋나는 해가 있다
/// (2027년 설날은 2월 7일인데 중국력은 2월 6일). 그래서 중국력 달력 대신 한국 음력 표를 쓴다.
enum KoreanLunar {

    /// 표가 담은 음력 해 (그 해 설날이 든 양력 연도)
    private static let firstYear = 1900

    /// 음력 한 해를 한 칸에. 아래 13비트는 달마다 큰달(30일)인지, 그 위 4비트는 윤달이 붙는 달(없으면 0),
    /// 그 위는 설날이 양력 1월 1일에서 며칠 뒤인지. 시스템의 한국 음력 달력(.dangi, iOS 26 부터)에서 뽑았다.
    private static let table: [UInt32] = [
        0x3D16D2, 0x620752, 0x4C0EA5, 0x38B64A, 0x5C064B, 0x440A9B, 0x309556, 0x56056A, 0x400B59, 0x2A5752,
        0x500752, 0x3ADB25, 0x600B25, 0x480A4B, 0x32B29B, 0x580AAD, 0x44056A, 0x2C4B69, 0x520BA9, 0x3EFB52,
        0x640D92, 0x4C0D25, 0x36BA4D, 0x5C0956, 0x4602B5, 0x2E95AD, 0x5606D4, 0x400DA9, 0x2C5D92, 0x500E92,
        0x3ACD26, 0x5E0527, 0x480A57, 0x32B2B6, 0x580ADA, 0x4406D4, 0x2E6EA9, 0x520749, 0x3CF693, 0x620A93,
        0x4C052B, 0x34CA5B, 0x5A096D, 0x460B6A, 0x329B54, 0x560BA4, 0x400B49, 0x2A5A93, 0x500A95, 0x38F52B,
        0x5E052D, 0x480AAD, 0x34B56A, 0x580DB2, 0x440DA4, 0x2E7D49, 0x540D4A, 0x3D1A95, 0x620A96, 0x4C0556,
        0x36CAB5, 0x5A0AD5, 0x4606D2, 0x308EA5, 0x560EA5, 0x400E4A, 0x2A6C96, 0x4E0A9B, 0x3AF556, 0x5E056A,
        0x480B59, 0x34B752, 0x5A0752, 0x420725, 0x2C964B, 0x520A4B, 0x3D12AB, 0x6002AD, 0x4A056B, 0x36CB69,
        0x5C0DA9, 0x460D92, 0x309B25, 0x560D25, 0x415A4D, 0x640A56, 0x4E02B6, 0x38D5AD, 0x6006D4, 0x480DA9,
        0x34BD92, 0x5A0E92, 0x440D26, 0x2C6A56, 0x500A57, 0x3D12B6, 0x620B5A, 0x4C06D4, 0x36AEC9, 0x5C0749,
        0x460693, 0x2E9527, 0x54052B, 0x3E0A5B, 0x2A555A, 0x4E036A, 0x38FB55, 0x600BA4, 0x4A0B49, 0x32BA93,
        0x580A95, 0x42052D, 0x2C6A5D, 0x500AAD, 0x3D35AA, 0x6205D2, 0x4C0DA5, 0x36BD4A, 0x5C0D4A, 0x460A95,
        0x30952D, 0x540556, 0x3E0AB5, 0x2A55AA, 0x5006D2, 0x38CEA5, 0x5E0EA5, 0x4A0E4A, 0x34AC96, 0x560C9B,
        0x42055A, 0x2C6AD5, 0x520B69, 0x3D7752, 0x620752, 0x4C0B25, 0x36D64B, 0x5A0A4B, 0x4404AB, 0x2EA55B,
        0x54056D, 0x3E0B69, 0x2A5B52, 0x500D92, 0x3AFD25, 0x5E0D25, 0x480A4D, 0x32B4AD, 0x5802B6, 0x4005B5,
        0x2C6DA9, 0x520EA9, 0x3F1D92, 0x620E92, 0x4C0D26, 0x36CA56, 0x5A0A57, 0x4404D6, 0x2E86B5, 0x5406D5,
        0x400EC9, 0x2A6E92, 0x4E0693, 0x38F52B, 0x5E052B, 0x460A5B, 0x32B55A, 0x58056A, 0x420B55, 0x2C9749,
        0x520B49, 0x3D1A93, 0x620A95, 0x4A052D, 0x34CAAD, 0x5A0AB5, 0x4605AA, 0x2E8BA5, 0x540DA5, 0x400D4A,
        0x2A7A95, 0x4E0C95, 0x38F52E, 0x5E0556, 0x480AB5, 0x32B5B2, 0x5806D2, 0x420EA5, 0x2E9E4A, 0x52064A,
        0x3B0C97, 0x600CAB, 0x4C055A, 0x34CAD5, 0x5A0B69, 0x460752, 0x308EA5, 0x540B25, 0x3E064B, 0x287497,
        0x4E04AB
    ]

    private struct Year {
        let start: Int                                        // 설날의 날 번호
        let months: [(month: Int, isLeap: Bool, length: Int)]
    }

    private static let years: [Year] = table.enumerated().map { index, packed in
        let leap = Int(packed >> 13 & 0xF)
        var months: [(month: Int, isLeap: Bool, length: Int)] = []
        for month in 1...12 {
            months.append((month, false, 0))
            if month == leap { months.append((month, true, 0)) }
        }
        for i in months.indices { months[i].length = packed >> UInt32(i) & 1 == 1 ? 30 : 29 }
        return Year(start: dayNumber(year: firstYear + index, month: 1, day: 1) + Int(packed >> 17), months: months)
    }

    private static let gregorian = Calendar(identifier: .gregorian)

    /// 표 밖의 해(1900년 전 · 2100년 뒤)에만 쓰는 중국력 달력
    private static let chinese = Calendar(identifier: .chinese)

    /// 양력 날짜를 하루에 1씩 느는 번호로 (날짜 사이를 빼고 더하려고)
    private static func dayNumber(year: Int, month: Int, day: Int) -> Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yearOfEra = y - era * 400
        let dayOfYear = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
        return era * 146097 + yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
    }

    private static func year(_ gregorianYear: Int) -> Year? {
        years.indices.contains(gregorianYear - firstYear) ? years[gregorianYear - firstYear] : nil
    }

    /// 양력 날짜의 음력 구성 요소 (월/일/윤달 여부)
    static func components(from date: Date) -> (month: Int, day: Int, isLeap: Bool) {
        let c = fullComponents(from: date)
        return (c.month, c.day, c.isLeap)
    }

    /// 음력 해까지. 해는 그 음력 해의 설날이 든 양력 연도다 (1963년 1월 15일 → 1962년 12월 20일).
    static func fullComponents(from date: Date) -> (year: Int, month: Int, day: Int, isLeap: Bool) {
        let solar = gregorian.dateComponents([.year, .month, .day], from: date)
        let number = dayNumber(year: solar.year ?? 0, month: solar.month ?? 1, day: solar.day ?? 1)
        // 설날 전이면 지난 음력 해에 든 날이다
        let lunarYear = [solar.year ?? 0, (solar.year ?? 0) - 1].lazy
            .compactMap { y in year(y).map { (number: y, start: $0.start, months: $0.months) } }
            .first { $0.start <= number }
        guard let lunarYear else {
            let comps = chinese.dateComponents([.month, .day], from: date)
            let beforeNewYear = (comps.month ?? 0) >= 11 && (solar.month ?? 0) <= 2
            return ((solar.year ?? 0) - (beforeNewYear ? 1 : 0), comps.month ?? 0, comps.day ?? 0, comps.isLeapMonth ?? false)
        }
        var rest = number - lunarYear.start
        for entry in lunarYear.months {
            if rest < entry.length { return (lunarYear.number, entry.month, rest + 1, entry.isLeap) }
            rest -= entry.length
        }
        return (lunarYear.number, 0, 0, false)
    }

    /// 그 양력 연도에 설날이 든 음력 해에서, 주어진 음력 월/일의 양력 날짜. 그런 날이 없으면 nil.
    static func solarDate(lunarMonth month: Int,
                          lunarDay day: Int,
                          isLeap: Bool,
                          gregorianYear year: Int) -> Date? {
        guard let lunarYear = self.year(year) else {
            return chineseSolarDate(lunarMonth: month, lunarDay: day, isLeap: isLeap, gregorianYear: year)
        }
        var number = lunarYear.start
        for entry in lunarYear.months {
            if entry.month == month && entry.isLeap == isLeap {
                guard (1...entry.length).contains(day),
                      let newYear = gregorian.date(from: DateComponents(year: year, month: 1, day: 1)) else { return nil }
                return gregorian.date(byAdding: .day,
                                      value: number + day - 1 - dayNumber(year: year, month: 1, day: 1),
                                      to: newYear)
            }
            number += entry.length
        }
        return nil
    }

    private static func chineseSolarDate(lunarMonth month: Int,
                                         lunarDay day: Int,
                                         isLeap: Bool,
                                         gregorianYear year: Int) -> Date? {
        // 해당 양력 연도의 중간 지점에서 중국력 연/사이클 값을 얻는다 (설 이후를 보장)
        guard let midYear = gregorian.date(from: DateComponents(year: year, month: 7, day: 1)) else {
            return nil
        }
        var lunar = DateComponents()
        lunar.era = chinese.component(.era, from: midYear)
        lunar.year = chinese.component(.year, from: midYear)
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

    /// 해를 묻지 않고 받은 음력 날(매년 반복)을 담아 둘 양력 날짜. 올해 그 달이 29일까지거나 윤달이 없으면
    /// 그날이 정말 있는 가까운 해를 골라, 30일이 29일로 · 윤달이 평달로 바뀌어 저장되지 않게 한다.
    static func anchor(month: Int, day: Int, isLeap: Bool, from year: Int) -> Date? {
        (year...max(year, firstYear + table.count - 1)).lazy.compactMap {
            solarDate(lunarMonth: month, lunarDay: day, isLeap: isLeap, gregorianYear: $0)
        }.first ?? occurrence(month: month, day: day, isLeap: isLeap, inGregorianYear: year)
    }

    /// 그 음력 달이 며칠까지 있는지 (29 또는 30). 표 밖의 해는 30.
    static func monthLength(month: Int, isLeap: Bool, year: Int) -> Int {
        self.year(year)?.months.first { $0.month == month && $0.isLeap == isLeap }?.length ?? 30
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

/// 편집 화면에서 고르는 음력 날. 보이는 날과 저장되는 날이 늘 같다.
struct LunarPick: Equatable {
    /// 설날이 든 양력 연도
    var year: Int
    var month: Int
    var day: Int
    var isLeap: Bool

    init(date: Date) {
        let c = KoreanLunar.fullComponents(from: date)
        year = c.year
        month = max(c.month, 1)
        day = max(c.day, 1)
        isLeap = c.isLeap
    }

    var hasLeapMonth: Bool { KoreanLunar.leapMonthExists(month: month, gregorianYear: year) }
    var monthLength: Int { KoreanLunar.monthLength(month: month, isLeap: isLeap, year: year) }

    /// 그 해에 없는 윤달 · 30일을 고른 채로 두지 않는다
    var settled: LunarPick {
        var pick = self
        if pick.isLeap && !pick.hasLeapMonth { pick.isLeap = false }
        pick.day = min(pick.day, pick.monthLength)
        return pick
    }

    /// 양력 날짜
    var date: Date? {
        KoreanLunar.occurrence(month: month, day: day, isLeap: isLeap, inGregorianYear: year)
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
