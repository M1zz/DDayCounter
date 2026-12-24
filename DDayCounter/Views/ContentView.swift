//
//  ContentView.swift
//  DDayCounter
//
//  첫 화면의 새 부품 — 밤하늘 · 행 · 빈 화면
//

import SwiftUI

/// 바탕: 아이콘과 같은 밤하늘과 별 몇 개
struct NightSkyBackground: View {
    /// (가로 %, 세로 %, 밝기)
    private static let stars: [(Double, Double, Double)] = [
        (0.08, 0.09, 0.7), (0.22, 0.04, 0.4), (0.71, 0.07, 0.8), (0.90, 0.14, 0.5),
        (0.60, 0.03, 0.4), (0.36, 0.12, 0.5), (0.84, 0.30, 0.3), (0.05, 0.34, 0.4)
    ]

    var body: some View {
        Night.sky
            .overlay(
                GeometryReader { geo in
                    ForEach(0..<Self.stars.count, id: \.self) { i in
                        let s = Self.stars[i]
                        Circle()
                            .fill(.white.opacity(s.2))
                            .frame(width: 2, height: 2)
                            .position(x: geo.size.width * s.0, y: geo.size.height * s.1)
                    }
                }
            )
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

/// 편집 시트가 열 대상
enum EditorTarget: Identifiable {
    case new
    case edit(DDayItem)

    var id: String {
        switch self {
        case .new: return "new"
        case .edit(let item): return item.id.uuidString
        }
    }

    var item: DDayItem? {
        if case .edit(let item) = self { return item }
        return nil
    }
}

/// 목록의 한 행: 왼쪽은 그날의 달, 오른쪽은 남은 날
struct DDayRow: View {
    let item: DDayItem
    let isPinned: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // 큰 글씨에서는 남은 날을 이름 아래로 내려 이름이 잘리지 않게 한다
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 14))
        layout {
            HStack(spacing: 14) {
                MoonView(lunarDay: item.moonDay(), size: 34)
                VStack(alignment: .leading, spacing: 3) {
                    TitleLine(item: item, isPinned: isPinned, font: .headline)
                    Text(item.shortDateLine())
                        .font(.subheadline)
                        .foregroundStyle(Night.starlight)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .minimumScaleFactor(0.8)
                }
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(count.number)
                    .font(.title2.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                if item.style != .dday || item.dayDifference() < 0 {
                    Text(count.unit)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Night.starlight)
                }
            }
            .lineLimit(1)
        }
        .contentShape(Rectangle())
    }

    private var count: (number: String, unit: String) { item.countParts() }
}

/// 이름과 누구의 날인지, 위젯에 고정했는지
struct TitleLine: View {
    let item: DDayItem
    let isPinned: Bool
    let font: Font

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(item.title)
                .font(font)
                .foregroundStyle(.white)
            if !item.relation.isEmpty {
                Text(item.relation)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Night.starlight)
            }
            if isPinned {
                Image(systemName: "pin.fill")
                    .font(.caption2)
                    .foregroundStyle(Night.starlight)
            }
        }
        .lineLimit(1)
        .allowsTightening(true)
    }
}

/// 비어 있을 때 표시
struct EmptyStateView: View {
    let onAdd: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            MoonView(lunarDay: 3, size: 96)
            Text("No dates yet")
                .font(.title3.bold())
                .foregroundStyle(.white)
            Text("Add lunar birthdays and memorial days\nto see when they fall this year.")
                .font(.subheadline)
                .foregroundStyle(Night.starlight)
                .multilineTextAlignment(.center)
            Button(action: onAdd) {
                Text("Add a Date")
                    .font(.headline)
                    .foregroundStyle(Night.sky)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 13)
                    .background(Color.white)
            }
            .buttonStyle(.plain)
            .padding(.top, 10)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
