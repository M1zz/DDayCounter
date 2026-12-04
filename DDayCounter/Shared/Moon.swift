//
//  Moon.swift
//  DDayCounter
//
//  그날 뜨는 달 — 음력 날짜는 곧 달의 모양이다 (앱 / 위젯 공용)
//  색은 넷뿐이다: 밤하늘 바탕, 달에만 쓰는 달 노랑, 남은 날 숫자에만 쓰는 산호, 보조 글자의 별빛 회색.
//

import SwiftUI

/// 화면의 색. 라이트에서도 밤하늘이라 라이트 · 다크 값이 같고 고대비만 다르다 (에셋 colorset)
enum Night {
    static let sky = Color("NightSky")
    /// 달과 "저장" 같은 주요 글자 (밤하늘 위 13:1)
    static let moon = Color("MoonYellow")
    /// 남은 날 숫자와 지우기 (밤하늘 위 6.1:1, 고대비 8.7:1)
    static let coral = Color("Coral")
    /// 보조 글자 (8.8:1)
    static let starlight = Color("Starlight")
    /// 달의 어두운 쪽
    static let moonShade = Color("MoonShade")
    /// 줄을 나누는 가는 선
    static let hairline = Color.white.opacity(0.18)
}

/// 음력 날짜(1~30)의 달 모양. 초승(오른쪽이 밝음) → 보름 → 그믐(왼쪽이 밝음)
struct MoonPhaseShape: Shape {
    let lunarDay: Int

    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let phase = Double(lunarDay - 1) / 29.53 * 2 * .pi
        let k = cos(phase)                      // 1 = 삭, -1 = 망
        let side: CGFloat = lunarDay <= 15 ? 1 : -1
        let steps = 48
        var p = Path()
        // 밝은 쪽 가장자리를 위에서 아래로
        for i in 0...steps {
            let t = Double(i) / Double(steps) * .pi
            let pt = CGPoint(x: c.x + side * r * sin(t), y: c.y - r * cos(t))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        // 밝고 어두운 경계를 아래에서 위로
        for i in stride(from: steps, through: 0, by: -1) {
            let t = Double(i) / Double(steps) * .pi
            p.addLine(to: CGPoint(x: c.x + side * k * r * sin(t), y: c.y - r * cos(t)))
        }
        p.closeSubpath()
        return p
    }
}

/// 그 날의 얼굴. 음력으로 넣은 날은 그날 뜨는 달, 양력으로 넣은 날은 "양" 테두리 동그라미
struct MoonView: View {
    /// 음력 일(1~30). nil 이면 양력으로 넣은 날
    let lunarDay: Int?
    var size: CGFloat = 26

    var body: some View {
        Group {
            if let lunarDay {
                ZStack {
                    Circle().fill(Night.moonShade)
                    MoonPhaseShape(lunarDay: lunarDay).fill(Night.moon)
                }
            } else {
                Circle()
                    .strokeBorder(.white, lineWidth: max(1.5, size / 18))
                    .overlay(
                        Text("양")
                            .font(.system(size: size * 0.38, weight: .heavy))
                            .foregroundStyle(.white)
                    )
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

enum MoonName {
    /// 음력 일 → 그날 뜨는 달을 부르는 말 (예: 3 → "초사흘 달이 뜨는 날")
    static func phrase(lunarDay: Int) -> String {
        switch lunarDay {
        case 1: return "달이 숨는 초하루"
        case 3: return "초사흘 달이 뜨는 날"
        case 2...5: return "초승달이 뜨는 날"
        case 6...9: return "상현달이 뜨는 날"
        case 10...13: return "차오르는 달이 뜨는 날"
        case 14...16: return "보름달이 뜨는 날"
        case 17...21: return "기우는 달이 뜨는 날"
        case 22...24: return "하현달이 뜨는 날"
        case 25...28: return "그믐달이 뜨는 날"
        default: return "달이 숨는 그믐"
        }
    }
}

// MARK: - 그 날을 보여 줄 때 쓰는 말

extension DDayItem {
    /// 다음에 돌아오는 날의 음력 일. 양력으로 넣은 날은 nil
    func moonDay(reference: Date = Date()) -> Int? {
        guard isLunar else { return nil }
        let day = KoreanLunar.components(from: effectiveDate(reference: reference)).day
        return day == 0 ? nil : day
    }

    /// 큰 숫자와 그 뒤에 붙는 말 (예: ("9", "일 남음"), ("오늘", ""), ("100", "일째"))
    func countParts(reference: Date = Date()) -> (number: String, unit: String) {
        switch style {
        case .dday:
            let diff = dayDifference(reference: reference)
            if diff > 0 { return ("\(diff)", "일 남음") }
            if diff == 0 { return ("오늘", "") }
            return ("\(-diff)", "일 지남")
        case .cumulative:
            let cal = Calendar.current
            let days = (cal.dateComponents([.day], from: cal.startOfDay(for: date),
                                           to: cal.startOfDay(for: reference)).day ?? 0) + 1
            if days >= 1 { return ("\(days)", "일째") }
            return ("\(1 - days)", "일 뒤 시작")
        }
    }

    /// 목록 한 줄의 설명 (예: "음 11.3 → 12월 11일 금", 양력이면 "양력 · 4월 27일 화")
    func shortDateLine(reference: Date = Date()) -> String {
        let target = effectiveDate(reference: reference)
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        let sameYear = Calendar.current.component(.year, from: target) == Calendar.current.component(.year, from: reference)
        f.dateFormat = sameYear ? "M월 d일 E" : "yyyy년 M월 d일 E"
        let solar = f.string(from: target)
        guard isLunar else { return "양력 · \(solar)" }
        let l = KoreanLunar.components(from: target)
        return "음 \(l.isLeap ? "윤" : "")\(l.month).\(l.day) → \(solar)"
    }

    /// VoiceOver 가 한 줄을 읽는 말
    func spokenSummary(reference: Date = Date()) -> String {
        let c = countParts(reference: reference)
        let who = relation.isEmpty ? "" : "\(relation), "
        return "\(who)\(title), \(c.number)\(c.unit), \(dateText(reference: reference))"
    }
}

// MARK: - 새 디자인 미리 써 보기

/// 새 화면(그날 뜨는 달)을 먼저 켜 보는 스위치. 기본은 꺼짐 — 쓰던 화면이 갑자기 바뀌지 않게.
/// 값은 App Group 에 두어 위젯도 같은 화면을 고른다.
/// 모두에게 낼 때 이 스위치와 `Legacy*` 파일을 지운다.
enum NewDesign {
    static let key = "design.new"
    static var defaults: UserDefaults { UserDefaults(suiteName: AppGroup.identifier) ?? .standard }
    static var isOn: Bool { defaults.bool(forKey: key) }
}
