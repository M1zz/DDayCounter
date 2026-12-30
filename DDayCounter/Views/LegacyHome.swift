//
//  LegacyHome.swift
//  DDayCounter
//
//  첫 화면의 옛 부품 — 행 · 빈 화면
//

//  ⚠️ 옛 화면 — 새 디자인(그날 뜨는 달)을 모두에게 내는 배포에서 이 파일을 지운다.
//

import LeeoKit
import SwiftUI

/// 목록의 한 행
struct LegacyDDayRow: View {
    let item: DDayItem
    let isPinned: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // 큰 글씨에서는 남은 날을 이름 아래로 내려 이름이 잘리지 않게 한다
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 14))
        // 이름표와 이름도 위아래로 두어 이름이 글자마다 꺾이지 않게 한다
        let nameLayout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 6))
        layout {
            layout {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(item.color.opacity(0.15))
                        .frame(width: 52, height: 52)
                    Text(item.symbol)
                        .font(.system(size: 26))
                        .accessibilityHidden(true)
                }

                VStack(alignment: .leading, spacing: 4) {
                    nameLayout {
                        if !item.relation.isEmpty {
                            LegacyRelationTag(text: item.relation, color: item.color)
                        }
                        Text(item.title)
                            .font(.headline)
                            .foregroundStyle(.primary)
                        if isPinned {
                            Image(systemName: "pin.fill")
                                .font(.caption2)
                                .foregroundStyle(.orange)
                        }
                    }
                    if let lunar = item.lunarText() {
                        Text(lunar)
                            .font(.subheadline)
                            .foregroundStyle(Color.subText)
                        Text(item.solarDateText())
                            .font(.subheadline)
                            .foregroundStyle(Color.subText)
                    } else {
                        Text(item.solarDateText())
                            .font(.subheadline)
                            .foregroundStyle(Color.subText)
                    }
                }
            }

            if !typeSize.isAccessibilitySize { Spacer() }

            Text(item.countText())
                .font(.title3.weight(.bold))
                .fontDesign(.rounded)
                .leeoRolling(item.countText())
                .foregroundStyle(item.color.readable)
        }
        .padding(.vertical, 4)
    }
}

/// 관계 표시 태그 (예: "엄마")
struct LegacyRelationTag: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(color.readable)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill(color.opacity(0.15)))
            .lineLimit(1)
            .fixedSize()
    }
}

/// 비어 있을 때 표시
struct LegacyEmptyStateView: View {
    let onAdd: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("No countdowns yet", systemImage: "calendar.badge.clock")
        } description: {
            Text("Add the dates that matter and\nkeep them in view with Home and Lock Screen widgets.")
        } actions: {
            Button(action: onAdd) {
                Label("Add a Date", systemImage: "plus")
                    .font(.headline)
                    .padding(.horizontal, 8)
            }
            .buttonStyle(.borderedProminent)
        }
    }
}

// MARK: - 읽히는 글자색

extension Color {
    /// 글자로 쓸 때의 색: 같은 색조를 밝은 화면에서는 진하게, 어두운 화면에서는 밝게 옮겨 바탕과 4.5:1 을 넘긴다.
    /// 면 · 그림에는 원래 색을 그대로 쓴다.
    var readable: Color {
        let base = UIColor(self)
        return Color(uiColor: UIColor { traits in
            let dark = traits.userInterfaceStyle == .dark
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            base.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a)
            func luminance(_ c: [CGFloat]) -> CGFloat {
                let l = c.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
                return 0.2126 * l[0] + 0.7152 * l[1] + 0.0722 * l[2]
            }
            // 옅은 색을 깐 칸(알약 · 회색 바탕) 위에서도 넘도록 조금 넉넉히 잡는다.
            let target: CGFloat = dark ? 0.31 : 0.125
            let end: CGFloat = dark ? 1 : 0
            var c = [r, g, b]
            for _ in 0..<40 {
                let l = luminance(c)
                if dark ? l >= target : l <= target { break }
                c = c.map { $0 + (end - $0) * 0.05 }
            }
            return UIColor(red: c[0], green: c[1], blue: c[2], alpha: 1)
        })
    }

    /// 덧붙이는 글자의 회색. 시스템 `.secondary` 는 흰 바탕과 3.4:1 이라 작은 글자에 모자란다.
    static let subText = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.72, green: 0.72, blue: 0.75, alpha: 1)
            : UIColor(red: 0.35, green: 0.35, blue: 0.38, alpha: 1)
    })
}
