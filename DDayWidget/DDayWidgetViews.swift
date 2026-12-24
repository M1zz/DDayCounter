//
//  DDayWidgetViews.swift
//  DDayWidget
//
//  홈 화면 / 잠금 화면 위젯의 뷰
//

import WidgetKit
import SwiftUI

/// 위젯 패밀리에 따라 알맞은 레이아웃을 그리는 진입 뷰
struct DDayWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    var entry: DDayProvider.Entry

    var body: some View {
        // 앱에서 새 화면을 켠 사람만 새 위젯을 본다 (모두에게 낼 때 이 갈래와 Legacy 파일을 지운다)
        if NewDesign.isOn {
            current
        } else {
            LegacyDDayWidgetEntryView(entry: entry)
        }
    }

    @ViewBuilder
    private var current: some View {
        switch family {
        case .systemSmall:
            HomeSmallView(entry: entry)
        case .systemMedium:
            HomeMediumView(entry: entry)
        case .accessoryCircular:
            LockCircularView(entry: entry)
        case .accessoryRectangular:
            LockRectangularView(entry: entry)
        case .accessoryInline:
            LockInlineView(entry: entry)
        default:
            HomeSmallView(entry: entry)
        }
    }
}

// MARK: - 홈 화면 (Small)

struct HomeSmallView: View {
    let entry: DDayProvider.Entry

    var body: some View {
        if let item = entry.item {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    MoonView(lunarDay: item.moonDay(reference: entry.date), size: 30)
                    Spacer()
                    if !item.relation.isEmpty {
                        WidgetRelationTag(item: item)
                    }
                }
                Spacer()
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                WidgetCount(item: item, reference: entry.date, size: 34)
                Text(item.shortDateLine(reference: entry.date))
                    .font(.caption2)
                    .foregroundStyle(Night.starlight)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .containerBackground(for: .widget) { Night.sky }
        } else {
            EmptyWidgetView()
        }
    }
}

// MARK: - 홈 화면 (Medium)

struct HomeMediumView: View {
    let entry: DDayProvider.Entry

    var body: some View {
        if let item = entry.item {
            HStack(spacing: 16) {
                MoonView(lunarDay: item.moonDay(reference: entry.date), size: 84)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        if !item.relation.isEmpty {
                            WidgetRelationTag(item: item)
                        }
                        Text(item.title)
                            .font(.headline)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    WidgetCount(item: item, reference: entry.date, size: 42)
                    Text(item.dateLines(reference: entry.date))
                        .font(.caption)
                        .foregroundStyle(Night.starlight)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .containerBackground(for: .widget) { Night.sky }
        } else {
            EmptyWidgetView()
        }
    }
}

// MARK: - 잠금 화면 (원형)

struct LockCircularView: View {
    let entry: DDayProvider.Entry

    var body: some View {
        if let item = entry.item {
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    LockMoon(item: item, reference: entry.date, size: 13)
                    Text(shortCount(item))
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                }
            }
            .containerBackground(for: .widget) { Color.clear }
        } else {
            Image(systemName: "calendar").containerBackground(for: .widget) { Color.clear }
        }
    }

    private func shortCount(_ item: DDayItem) -> String {
        item.countText(reference: entry.date)
    }
}

// MARK: - 잠금 화면 (직사각형)

struct LockRectangularView: View {
    let entry: DDayProvider.Entry

    var body: some View {
        if let item = entry.item {
            HStack(spacing: 8) {
                LockMoon(item: item, reference: entry.date, size: 22)
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.title)
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(item.countText(reference: entry.date))
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .lineLimit(1)
                    Text(item.shortDateLine(reference: entry.date))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
            }
            .containerBackground(for: .widget) { Color.clear }
        } else {
            Text("No Countdown").containerBackground(for: .widget) { Color.clear }
        }
    }
}

// MARK: - 잠금 화면 (인라인, 시계 위)

struct LockInlineView: View {
    let entry: DDayProvider.Entry

    var body: some View {
        if let item = entry.item {
            Label("\(item.title) \(item.countText(reference: entry.date))",
                  systemImage: "calendar")
        } else {
            Text("Add a countdown")
        }
    }
}

// MARK: - 관계 태그

struct WidgetRelationTag: View {
    let item: DDayItem

    var body: some View {
        Text(item.relation)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(Night.starlight)
            .lineLimit(1)
            .fixedSize()
    }
}

// MARK: - 남은 날 숫자 · 잠금 화면 달

/// 산호색 큰 숫자와 흰 단위 (예: 9 일 남음)
struct WidgetCount: View {
    let item: DDayItem
    let reference: Date
    let size: CGFloat

    var body: some View {
        let count = item.countParts(reference: reference)
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(count.number)
                .font(.system(size: size, weight: .black))
                .foregroundStyle(Night.coral)
            Text(count.unit)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(.white)
        }
        .minimumScaleFactor(0.6)
        .lineLimit(1)
    }
}

/// 잠금 화면용 달: 한 가지 색으로 그려지므로 밝은 쪽만 채우고 테두리를 두른다
struct LockMoon: View {
    let item: DDayItem
    let reference: Date
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle().strokeBorder(lineWidth: 1)
            if let day = item.moonDay(reference: reference) {
                MoonPhaseShape(lunarDay: day)
            } else {
                Text("S", comment: "Mark for a date counted on the solar calendar (한국어: 양)").font(.system(size: size * 0.5, weight: .heavy))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - 데이터 없음

struct EmptyWidgetView: View {
    var body: some View {
        VStack(spacing: 6) {
            MoonView(lunarDay: 3, size: 34)
            Text("Add a countdown\nin the app")
                .font(.caption2)
                .multilineTextAlignment(.center)
                .foregroundStyle(Night.starlight)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .containerBackground(for: .widget) { Night.sky }
    }
}
