//
//  LegacyHome.swift
//  DDayCounter
//
//  디데이 목록 메인 화면
//

//  ⚠️ 옛 화면 — 새 디자인(그날 뜨는 달)을 모두에게 내는 배포에서 이 파일을 지운다.
//

import AppIntents
import SwiftUI

struct LegacyContentView: View {
    @EnvironmentObject var store: DDayStore
    /// 열려 있는 편집 화면 (nil 이면 닫힘). 하나의 값으로 두어 시트가 늘 맞는 항목을 연다
    @State private var editor: EditorTarget?
    @AppStorage(DDaySiri.tipKey) private var showsSiriTip = true

    var body: some View {
        NavigationStack {
            Group {
                if store.items.isEmpty {
                    LegacyEmptyStateView { editor = .new }
                } else {
                    listContent
                }
            }
            .navigationTitle("Countdowns")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    SupportButton()
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        editor = .new
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add a Date")
                    .accessibilityInputLabels(["Add a Date", "Add", "New Date"])
                }
            }
            .sheet(item: $editor) { target in
                LegacyDDayEditorView(item: target.item)
                    .environmentObject(store)
            }
            #if DEBUG
            .onAppear {
                // 스토어 스크린샷용: 첫 디데이 편집 화면을 바로 연다
                if ProcessInfo.processInfo.arguments.contains("-ScreenshotEditor") {
                    editor = store.sortedByUpcoming.first { $0.isLunar }.map { .edit($0) }
                }
            }
            #endif
        }
    }

    private var listContent: some View {
        List {
            // Siri 에게 오늘 음력을 물을 수 있다고 한 번 알린다 (디데이가 생긴 뒤라 첫 안내와 겹치지 않는다)
            if showsSiriTip, !store.showsOnboarding {
                Section {
                    SiriTipView(intent: TodayLunarDateIntent(), isVisible: $showsSiriTip)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }
            Section {
                ForEach(store.sortedByUpcoming) { item in
                    Button {
                        editor = .edit(item)
                    } label: {
                        LegacyDDayRow(item: item, isPinned: store.pinnedID == item.id)
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    .swipeActions(edge: .leading) {
                        Button {
                            store.pinnedID = item.id
                        } label: {
                            Label("Pin to Widget", systemImage: "pin.fill")
                        }
                        .tint(.orange)
                    }
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            store.delete(item)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        .tint(.red)
                        ShareDayLink(item: item)
                            .tint(.accentColor)
                    }
                }
            } footer: {
                Text("Swipe a row left to send the days left. Swipe right to choose the date for the widget, marked 📌.")
                    .font(.caption)
                    .foregroundStyle(Color.subText)
            }
            // Siri와 단축어 — 설정 화면이 없어 목록 맨 아래에 둔다
            Section {
                DDaySiri.phraseList
                ShortcutsLink()
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            } header: {
                Text("Siri & Shortcuts")
                    .foregroundStyle(Color.subText)
            } footer: {
                Text("Say these to Siri without opening the app, or use them in the Shortcuts app.")
                    .foregroundStyle(Color.subText)
            }
        }
        .listStyle(.insetGrouped)
        .sensoryFeedback(.selection, trigger: store.pinnedID)
    }
}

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

#Preview {
    let store = DDayStore.shared
    DDayItem.samples.forEach { item in
        if !store.items.contains(where: { $0.id == item.id }) { store.items.append(item) }
    }
    return LegacyContentView().environmentObject(store)
}
