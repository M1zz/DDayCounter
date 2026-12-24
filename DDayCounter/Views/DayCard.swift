//
//  DayCard.swift
//  DDayCounter
//
//  기념일 하나는 카드 한 장이다. 목록에서 누르면 그 카드가 열리고, 보고 있는 그대로 가족에게 보낸다.
//  날짜가 아니라 "35일 남았어요" 가 먼저 보인다.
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
    static let size = CGSize(width: 360, height: 450)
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
                .font(.system(size: 17))
                .foregroundStyle(Night.starlight)
                .padding(.top, 4)
        }
        .foregroundStyle(.white)
        .padding(30)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(NightSkyBackground())
        // 인쇄한 카드처럼 안쪽에 두른 금빛 테. 보낸 그림에서도 한 장의 카드로 보인다
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Night.moon.opacity(0.55), lineWidth: 1.5)
                .padding(12)
        }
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

/// 앱의 첫 화면: 가장 가까운 기념일 카드 한 장. 나머지는 왼쪽 위 목록에 있다.
struct CardHome: View {
    @EnvironmentObject private var store: DDayStore
    /// 앱으로 돌아올 때 남은 날을 다시 센다
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var editor: EditorTarget?

    var body: some View {
        let _ = scenePhase
        NavigationStack {
            Group {
                if let item = store.sortedByUpcoming.first {
                    VStack(spacing: 0) {
                        GeometryReader { geo in
                            Button { editor = .edit(item) } label: {
                                DayCardFace(item: item, scale: DayCardFace.scale(in: geo.size))
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Tap to edit")
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                        // 카드는 그림이라 글자가 커지지 않는다. 큰 글씨를 쓰면 날짜를 글자로 한 번 더 보인다
                        if typeSize.isAccessibilitySize {
                            Text(item.dateText())
                                .font(.body.weight(.semibold))
                                .multilineTextAlignment(.center)
                                .padding([.horizontal, .bottom], 16)
                        }
                        SendCardButton(item: item)
                    }
                } else if store.newDesign {
                    EmptyStateView { editor = .new }
                } else {
                    LegacyEmptyStateView { editor = .new }
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Today · \(KoreanLunar.lunarString(from: Date()))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        AllDates()
                    } label: {
                        Image(systemName: "list.bullet")
                    }
                    .accessibilityLabel("All Dates")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    AddDateButton { editor = .new }
                }
            }
        }
        .sheet(item: $editor) { target in
            if store.newDesign {
                DDayEditorView(item: target.item)
            } else {
                LegacyDDayEditorView(item: target.item)
            }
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

/// 모든 기념일 목록 — 새 화면 · 옛 화면 가운데 고른 것
private struct AllDates: View {
    @EnvironmentObject private var store: DDayStore

    var body: some View {
        if store.newDesign { ContentView() } else { LegacyContentView() }
    }
}

/// 첫 화면과 목록이 같이 쓰는 날 넣기 단추
struct AddDateButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) { Image(systemName: "plus") }
            .accessibilityLabel("Add a Date")
            .accessibilityInputLabels(["Add a Date", "Add", "New Date"])
    }
}

/// 화면에 놓인 카드 한 장 (둥근 모서리와 그림자)
struct DayCardFace: View {
    let item: DDayItem
    let scale: CGFloat

    static func scale(in area: CGSize) -> CGFloat {
        max(0.1, min((area.width - 64) / DayCardView.size.width, (area.height - 48) / DayCardView.size.height, 1.5))
    }

    var body: some View {
        DayCardView(card: DayCard(item: item))
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .scaleEffect(scale)
            .frame(width: DayCardView.size.width * scale, height: DayCardView.size.height * scale)
            .shadow(color: .black.opacity(0.3), radius: 16, y: 8)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.spokenSummary())
            .accessibilityIdentifier("DayCard")
    }
}

/// 보고 있는 카드를 그대로 보낸다
struct SendCardButton: View {
    let item: DDayItem

    var body: some View {
        let card = DayCard(item: item)
        ShareLink(item: card, message: Text(verbatim: card.message),
                  preview: SharePreview(card.line, image: card)) {
            Label("Send This Card", systemImage: "square.and.arrow.up")
                .font(.headline)
                .foregroundStyle(Night.moon)
                .padding(.vertical, 8)
                .frame(maxWidth: 420, minHeight: 54)
                .background(Night.sky, in: Capsule())
                .overlay(Capsule().strokeBorder(Night.moon.opacity(0.55), lineWidth: 1.5))
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
    }
}

/// 간직한 카드들. 목록에서 누른 기념일의 카드가 가운데 놓이고, 옆으로 넘기면 다른 날의 카드가 나온다.
struct DayCardDeck: View {
    @EnvironmentObject private var store: DDayStore
    @Environment(\.dismiss) private var dismiss
    /// 가운데 놓인 카드
    @State private var current: UUID?
    @State private var editing: DDayItem?
    /// 열 때의 순서. 고쳐서 남은 날이 바뀌어도 보던 카드가 제자리에 있게 한다
    @State private var order: [UUID]

    init(item: DDayItem) {
        _current = State(initialValue: item.id)
        _order = State(initialValue: DDayStore.shared.sortedByUpcoming.map(\.id))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                GeometryReader { geo in deck(in: geo.size) }
                if let item = store.item(with: current) { SendCardButton(item: item) }
            }
            .background(Color(.systemGroupedBackground))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Edit") { editing = store.item(with: current) }
                }
            }
        }
        .sheet(item: $editing, onDismiss: {
            // 편집 화면에서 지웠으면 카드도 없다
            if store.item(with: current) == nil { dismiss() }
        }) { item in
            if store.newDesign {
                DDayEditorView(item: item)
            } else {
                LegacyDDayEditorView(item: item)
            }
        }
    }

    /// 양옆에 다음 카드가 살짝 보이게 놓는다
    private func deck(in area: CGSize) -> some View {
        let scale = DayCardFace.scale(in: area)
        let width = DayCardView.size.width * scale
        return ScrollView(.horizontal) {
            LazyHStack(spacing: 16) {
                ForEach(order.compactMap { store.item(with: $0) }) { item in
                    DayCardFace(item: item, scale: scale)
                }
            }
            .scrollTargetLayout()
            .frame(height: area.height)
        }
        .safeAreaPadding(.horizontal, max(0, (area.width - width) / 2))
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $current)
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: current)
    }
}

extension View {
    /// 목록에서 누른 기념일의 카드를 연다. 새 화면 · 옛 화면이 같이 쓴다.
    func dayCardDeck(_ item: Binding<DDayItem?>) -> some View {
        fullScreenCover(item: item) { DayCardDeck(item: $0) }
    }
}
