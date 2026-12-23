//
//  DayCard.swift
//  DDayCounter
//
//  가족에게 보내는 남은 날 카드 — 날짜가 아니라 "35일 남았어요" 가 먼저 보인다.
//  받은 사람이 나중에 봐도 헷갈리지 않게 센 날을 아래에 작게 적는다.
//

import SwiftUI
import UniformTypeIdentifiers

struct DayCard: Transferable {
    let item: DDayItem
    var today = Date()

    /// 함께 보내는 한 줄 (예: "할아버지 제사까지 35일 남았어요")
    var line: String {
        let days = item.dayDifference(reference: today)
        if item.style == .dday, days >= 0 {
            switch days {
            case 0: return String(localized: "\(item.title) is today")
            case 1: return String(localized: "\(item.title) is tomorrow")
            default: return String(localized: "\(days) days until \(item.title)")
            }
        }
        let count = item.countParts(reference: today)
        return "\(item.title) · \(count.number)\(AppLocale.isKorean ? "" : " ")\(count.unit)"
    }

    /// 매년 음력 날이면 앱 없이도 남은 날이 보이는 링크를 붙인다 (→ ClipDay.swift)
    var message: String {
        [line, ClipDay(item: item)?.url.absoluteString].compactMap { $0 }.joined(separator: "\n")
    }

    /// 보낼 때 그린다 — 목록이 그려질 때마다 그림을 만들지 않게
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { card in
            try await MainActor.run {
                guard let data = card.png() else { throw CocoaError(.fileWriteUnknown) }
                return data
            }
        }
    }

    @MainActor func png() -> Data? {
        let renderer = ImageRenderer(content: DayCardView(card: self))
        renderer.scale = 3
        return renderer.uiImage?.pngData()
    }
}

/// 카드 그림 (360×450, 세 배로 그려 1080×1350). 글자 크기는 그림이라 기기 설정을 따르지 않는다.
struct DayCardView: View {
    let card: DayCard

    var body: some View {
        let item = card.item
        VStack(spacing: 0) {
            face
            Text(item.title)
                .font(.system(size: 30, weight: .bold))
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .multilineTextAlignment(.center)
                .padding(.top, 18)
            Text(count.big)
                .font(.system(size: 128, weight: .black))
                .monospacedDigit()
                .foregroundStyle(Night.coral)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
            if !count.small.isEmpty {
                Text(count.small)
                    .font(.system(size: 34, weight: .heavy))
            }
            Spacer(minLength: 12)
            Text(item.dateText(reference: card.today))
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Night.starlight)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("Counted on \(AppLocale.string(card.today, ko: "M월 d일", en: "MMMd"))")
                .font(.system(size: 14))
                .foregroundStyle(Night.starlight)
                .padding(.top, 6)
        }
        .foregroundStyle(.white)
        .padding(28)
        .frame(width: 360, height: 450)
        .background(NightSkyBackground())
    }

    /// 음력 날은 그날 뜨는 달, 양력 날은 고른 그림
    @ViewBuilder
    private var face: some View {
        if let day = card.item.moonDay(reference: card.today) {
            MoonView(lunarDay: day, size: 84)
        } else {
            Text(card.item.symbol).font(.system(size: 68)).frame(height: 84)
        }
    }

    /// 가장 큰 글자와 그 아래 말 (예: "35일" / "남았어요")
    private var count: (big: String, small: String) {
        let days = card.item.dayDifference(reference: card.today)
        let parts = card.item.countParts(reference: card.today)
        guard card.item.style == .dday, days > 0 else { return (parts.number, parts.unit) }
        return (AppLocale.isKorean ? "\(days)일" : "\(days)",
                days == 1 ? String(localized: "day to go") : String(localized: "days to go"))
    }
}

/// 남은 날 카드를 보내는 단추. 목록과 편집 화면이 같이 쓴다.
struct ShareDayLink: View {
    let item: DDayItem

    var body: some View {
        let card = DayCard(item: item)
        ShareLink(item: card, message: Text(verbatim: card.message),
                  preview: SharePreview(card.line, image: card)) {
            Label("Send Days Left", systemImage: "square.and.arrow.up")
        }
    }
}
