//
//  ContentView.swift
//  DDayCounter
//
//  디데이 목록 메인 화면
//

import AppIntents
import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: DDayStore
    /// 열려 있는 편집 화면 (nil 이면 닫힘). 하나의 값으로 두어 시트가 늘 맞는 항목을 연다
    @State private var editor: EditorTarget?
    /// 열려 있는 카드 (누른 기념일)
    @State private var card: DDayItem?
    @AppStorage(DDaySiri.tipKey) private var showsSiriTip = true

    var body: some View {
        ZStack {
            NightSkyBackground()
            VStack(spacing: 0) {
                header
                if store.items.isEmpty {
                    EmptyStateView { editor = .new }
                } else {
                    listContent
                }
            }
        }
        .dayCardDeck($card)
        .sheet(item: $editor) { target in
            DDayEditorView(item: target.item)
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

    /// 맨 위 한 줄: 오늘의 음력 날짜와 날 넣기
    private var header: some View {
        HStack {
            Text("Today · \(KoreanLunar.lunarString(from: Date()))")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Night.starlight)
            Spacer()
            SupportButton()
                .font(.title3)
                .foregroundStyle(Night.starlight)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
            Button {
                editor = .new
            } label: {
                Image(systemName: "plus")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Night.moon)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Add a Date")
            .accessibilityInputLabels(["Add a Date", "Add", "New Date"])
        }
        .padding(.leading, 20)
        .padding(.trailing, 8)
    }

    private var listContent: some View {
        let sorted = store.sortedByUpcoming
        return List {
            // Siri 에게 오늘 음력을 물을 수 있다고 한 번 알린다 (디데이가 생긴 뒤라 첫 안내와 겹치지 않는다)
            if showsSiriTip, !store.showsOnboarding {
                SiriTipView(intent: TodayLunarDateIntent(), isVisible: $showsSiriTip)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            if let first = sorted.first {
                row(first) { NearestDayView(item: first, isPinned: store.pinnedID == first.id) }
                    .listRowSeparator(.hidden, edges: .top)
            }
            ForEach(sorted.dropFirst()) { item in
                row(item) { DDayRow(item: item, isPinned: store.pinnedID == item.id) }
            }
            Text("Tap a date to open its card. Swipe left to delete it, or right to pin it to the widget.")
                .font(.caption)
                .foregroundStyle(Night.starlight)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden, edges: .bottom)
            // Siri와 단축어 — 설정 화면이 없어 목록 맨 아래에 둔다
            VStack(alignment: .leading, spacing: 8) {
                Text("Siri & Shortcuts")
                    .font(.caption.weight(.bold))
                DDaySiri.phraseList
                    .font(.caption)
                ShortcutsLink()
                    .frame(maxWidth: .infinity)
            }
            .foregroundStyle(Night.starlight)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .sensoryFeedback(.selection, trigger: store.pinnedID)
    }

    /// 한 줄: 누르면 카드, 밀어서 위젯 고정 · 지우기
    private func row<Content: View>(_ item: DDayItem, @ViewBuilder label: () -> Content) -> some View {
        Button {
            card = item
        } label: {
            label()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.spokenSummary() + (store.pinnedID == item.id ? String(localized: ", pinned to the widget") : ""))
        .accessibilityHint("Opens its card")
        .listRowInsets(EdgeInsets(top: 10, leading: 20, bottom: 10, trailing: 20))
        .listRowBackground(Color.clear)
        .listRowSeparatorTint(Night.hairline)
        .swipeActions(edge: .leading) {
            Button {
                store.pinnedID = item.id
            } label: {
                Label("Pin to Widget", systemImage: "pin.fill")
            }
            .tint(Night.moonShade)
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                store.delete(item)
            } label: {
                Label("Delete", systemImage: "trash")
            }
            .tint(.red)
        }
    }
}

/// Siri · 단축어 소개. 설정 화면이 없어 두 목록(새 · 옛 화면) 맨 아래에 같은 말을 둔다.
enum DDaySiri {
    /// 첫 소개(SiriTipView)를 닫았는지
    static let tipKey = "siriTip.todayLunar"

    /// Siri 에게 할 수 있는 말 (→ DDayIntents.swift 의 DDayShortcuts 문구, 앱 이름은 InfoPlist.xcstrings 의 언어별 이름)
    static let phrases: [LocalizedStringKey] = [
        "“What's today's lunar date in Lunar Calc”",
        "“How many days are left in Lunar Calc”",
        "“Convert a date to lunar in Lunar Calc”"
    ]

    static var phraseList: some View {
        ForEach(phrases.indices, id: \.self) { index in
            Label(phrases[index], systemImage: "waveform")
        }
    }
}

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

/// 가장 가까운 날 하나: 그날 뜨는 달과 함께 크게
struct NearestDayView: View {
    let item: DDayItem
    let isPinned: Bool

    var body: some View {
        let count = item.countParts()
        VStack(spacing: 4) {
            MoonView(lunarDay: item.moonDay(), size: 96)
                .padding(.bottom, 8)
            Text(item.moonDay().map(MoonName.phrase(lunarDay:)) ?? String(localized: "Counted on the solar calendar"))
                .font(.footnote.weight(.heavy))
                .kerning(1)
                .foregroundStyle(item.isLunar ? Night.moon : Night.starlight)
            TitleLine(item: item, isPinned: isPinned, font: .title2.bold())
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(count.number)
                    .font(.system(size: 56, weight: .black))
                    .foregroundStyle(Night.coral)
                    .monospacedDigit()
                Text(count.unit)
                    .font(.headline)
                    .foregroundStyle(.white)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            Text(longDateLine)
                .font(.footnote)
                .foregroundStyle(Night.starlight)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
        .padding(.bottom, 10)
        .contentShape(Rectangle())
    }

    /// 예: "음력 11월 3일 → 2026년 12월 11일 금요일"
    private var longDateLine: String {
        let solar = AppLocale.string(item.effectiveDate(), ko: "yyyy년 M월 d일 EEEE", en: "yMMMMdEEEE")
        if let lunar = item.lunarText() { return "\(lunar) → \(solar)" }
        return solar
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

#Preview {
    let store = DDayStore.shared
    DDayItem.samples.forEach { item in
        if !store.items.contains(where: { $0.id == item.id }) { store.items.append(item) }
    }
    return ContentView().environmentObject(store)
}
