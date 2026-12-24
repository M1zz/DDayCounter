//
//  DayCard.swift
//  DDayCounter
//
//  기념일 하나는 카드 한 장이다. 첫 화면에서 누르면 그 카드가 열리고, 보고 있는 그대로 가족에게 보낸다.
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

    /// 가장 큰 글자와 그 아래 말 (예: "35일" / "남았어요")
    var count: (big: String, small: String) {
        let days = item.dayDifference(reference: today)
        let parts = item.countParts(reference: today)
        guard item.style == .dday, days > 0 else { return (parts.number, parts.unit) }
        return (AppLocale.isKorean ? "\(days)일" : "\(days)",
                days == 1 ? String(localized: "day to go") : String(localized: "days to go"))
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
        let renderer = ImageRenderer(content: DayCardPicture(card: self))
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
            DayFace(card: card, size: 84)
                .background { Circle().fill(Night.moon.opacity(0.28)).blur(radius: 34).scaleEffect(1.5) }
            Text(item.title)
                .font(.system(size: 30, weight: .bold))
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .multilineTextAlignment(.center)
                .padding(.top, 18)
            Text(card.count.big)
                .font(.system(size: 128, weight: .black))
                .monospacedDigit()
                .foregroundStyle(Night.coral)
                // 카드에서 도드라진 숫자
                .shadow(color: .black.opacity(0.7), radius: 0, y: 3)
                .shadow(color: .black.opacity(0.5), radius: 10, y: 8)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
            if !card.count.small.isEmpty {
                Text(card.count.small)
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
        .background {
            // 왼쪽 위가 밝고 오른쪽 아래가 어둡다
            NightSkyBackground().overlay(LinearGradient(colors: [.white.opacity(0.17), .white.opacity(0.02), .black.opacity(0.4)],
                                                        startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        // 인쇄한 카드처럼 안쪽에 두른 금빛 테. 보낸 그림에서도 한 장의 카드로 보인다
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(LinearGradient(colors: [Foil.light, Foil.dark, Foil.light, Foil.dark],
                                             startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2)
                .shadow(color: .black.opacity(0.8), radius: 0.5, y: 1.5)
                .padding(12)
        }
    }
}

/// 앱의 첫 화면: 가장 가까운 날을 크게, 그 아래에 다른 기념일. 누르면 그 줄이 카드로 펼쳐지며 상세 화면이 된다.
struct CardHome: View {
    @EnvironmentObject private var store: DDayStore
    /// 앱으로 돌아올 때 남은 날을 다시 센다
    @Environment(\.scenePhase) private var scenePhase
    @Namespace private var cards
    @State private var editor: EditorTarget?
    /// 열려 있는 카드
    @State private var path: [UUID] = []

    var body: some View {
        let _ = scenePhase
        NavigationStack(path: $path) {
            Group {
                if !store.items.isEmpty {
                    days
                } else if store.newDesign {
                    EmptyStateView { editor = .new }
                } else {
                    LegacyEmptyStateView { editor = .new }
                }
            }
            .background {
                if store.newDesign { NightSkyBackground() } else { Color(.systemGroupedBackground).ignoresSafeArea() }
            }
            .navigationDestination(for: UUID.self) { id in
                DayCardPage(id: id).cardOpens(from: id, in: cards)
            }
            .navigationTitle("Today · \(KoreanLunar.lunarString(from: Date()))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { SupportButton() }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { editor = .new } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Add a Date")
                        .accessibilityInputLabels(["Add a Date", "Add", "New Date"])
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

    private var days: some View {
        let sorted = store.sortedByUpcoming
        return List {
            Section {
                ForEach(sorted.prefix(1)) { item in
                    // 크게 보이는 날에는 줄 끝 화살표를 달지 않는다
                    row(item) {
                        Button { path = [item.id] } label: { NearestDay(item: item).cardSource(item.id, in: cards) }
                            .buttonStyle(.plain)
                    }
                    .listRowBackground(Color.clear)
                }
            }
            Section {
                ForEach(sorted.dropFirst()) { item in
                    row(item) {
                        NavigationLink(value: item.id) {
                            Group {
                                if store.newDesign {
                                    DDayRow(item: item, isPinned: store.pinnedID == item.id)
                                } else {
                                    LegacyDDayRow(item: item, isPinned: store.pinnedID == item.id)
                                }
                            }
                            .cardSource(item.id, in: cards)
                        }
                    }
                    .listRowBackground(store.newDesign ? Color.clear : Color(.secondarySystemGroupedBackground))
                    .listRowSeparatorTint(store.newDesign ? Night.hairline : nil)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .sensoryFeedback(.selection, trigger: store.pinnedID)
    }

    /// 누르면 카드, 밀어서 위젯 고정 · 지우기
    private func row<Content: View>(_ item: DDayItem, @ViewBuilder content: () -> Content) -> some View {
        content()
            .accessibilityHint("Opens its card")
            .swipeActions(edge: .leading) {
                Button { store.pinnedID = item.id } label: { Label("Pin to Widget", systemImage: "pin.fill") }
                    .tint(.orange)
            }
            .swipeActions(edge: .trailing) {
                Button(role: .destructive) { store.delete(item) } label: { Label("Delete", systemImage: "trash") }
                    .tint(.red)
            }
    }
}

/// 가장 가까운 날 하나를 크게
private struct NearestDay: View {
    @EnvironmentObject private var store: DDayStore
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = 96
    let item: DDayItem

    /// 밝은 바탕에서도 또렷한 산호색 (4.5:1 위). 어두운 바탕에서는 원래 산호색
    private static let lightCoral = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(Night.coral) : UIColor(red: 0.79, green: 0.2, blue: 0.17, alpha: 1)
    })

    var body: some View {
        let card = DayCard(item: item)
        VStack(spacing: 2) {
            DayFace(card: card, size: 84)
                .padding(.bottom, 12)
            Text(item.title)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            Text(card.count.big)
                .font(.system(size: numberSize, weight: .black))
                .monospacedDigit()
                .foregroundStyle(store.newDesign ? Night.coral : Self.lightCoral)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
            if !card.count.small.isEmpty {
                Text(card.count.small).font(.title2.weight(.heavy))
            }
            Text(item.dateText())
                .font(.body)
                .foregroundStyle(store.newDesign ? Night.starlight : Color.subText)
                .multilineTextAlignment(.center)
                .padding(.top, 10)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

/// 음력 날은 그날 뜨는 둥근 달, 양력 날은 고른 그림
struct DayFace: View {
    let card: DayCard
    let size: CGFloat

    var body: some View {
        if let day = card.item.moonDay(reference: card.today) {
            MoonView(lunarDay: day, size: size)
                // 가장자리로 갈수록 그늘지는 공처럼. 어두운 쪽이 빛나면 달 모양이 달라 보이므로 빛은 얹지 않는다
                .overlay {
                    Circle().fill(RadialGradient(colors: [.black.opacity(0), .black.opacity(0.4)],
                                                 center: UnitPoint(x: 0.36, y: 0.3), startRadius: size * 0.3, endRadius: size * 0.8))
                }
                .shadow(color: .black.opacity(0.35), radius: size * 0.08, y: size * 0.06)
        } else {
            Text(card.item.symbol)
                .font(.system(size: size * 0.8))
                .frame(height: size)
                .shadow(color: .black.opacity(0.35), radius: size * 0.08, y: size * 0.06)
                .accessibilityHidden(true)
        }
    }
}

extension View {
    /// 목록의 줄이 카드로 펼쳐지고, 뒤로 가면 그 줄로 돌아간다 (iOS 18부터. 그 전에는 보통 화면처럼 옆에서 들어온다)
    @ViewBuilder
    func cardSource(_ id: UUID, in cards: Namespace.ID) -> some View {
        if #available(iOS 18, *) { matchedTransitionSource(id: id, in: cards) } else { self }
    }

    @ViewBuilder
    func cardOpens(from id: UUID, in cards: Namespace.ID) -> some View {
        if #available(iOS 18, *) { navigationTransition(.zoom(sourceID: id, in: cards)) } else { self }
    }
}

/// 손에 든 카드 한 장: 두께 · 위에서 받는 빛 · 바닥에 지는 그림자. 화면과 보내는 그림이 같이 쓴다.
struct DayCardFace: View {
    let card: DayCard
    let scale: CGFloat

    static func scale(in area: CGSize) -> CGFloat {
        max(0.1, min((area.width - 64) / DayCardView.size.width, (area.height - 64) / DayCardView.size.height, 1.5))
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        DayCardView(card: card)
            .clipShape(shape)
            // 빛을 받는 위쪽 모서리와 그늘진 아래쪽 모서리
            .overlay {
                shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.08), .black.opacity(0.5)],
                                                  startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5)
            }
            // 카드의 두께 — 금빛 옆면
            .background {
                shape.fill(LinearGradient(colors: [Foil.dark, Foil.light, Foil.dark], startPoint: .leading, endPoint: .trailing))
                    .offset(y: 6)
            }
            .shadow(color: .black.opacity(0.35), radius: 4, y: 5)
            .shadow(color: .black.opacity(0.25), radius: 22, y: 20)
            .scaleEffect(scale)
            .frame(width: DayCardView.size.width * scale, height: DayCardView.size.height * scale)
    }
}

/// 금박의 밝은 곳과 어두운 곳
private enum Foil {
    static let light = Color(red: 1.0, green: 0.90, blue: 0.62)
    static let dark = Color(red: 0.62, green: 0.45, blue: 0.18)
}

/// 보내는 그림: 밝은 바닥에 놓인 카드 (360×450, 세 배로 그려 1080×1350)
private struct DayCardPicture: View {
    let card: DayCard

    var body: some View {
        DayCardFace(card: card, scale: 0.86)
            .frame(width: DayCardView.size.width, height: DayCardView.size.height)
            .background(LinearGradient(colors: [Color(white: 0.97), Color(white: 0.82)], startPoint: .top, endPoint: .bottom))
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

/// 기념일 하나의 상세 화면: 카드 한 장. 고치기와 보내기가 여기 있다.
private struct DayCardPage: View {
    @EnvironmentObject private var store: DDayStore
    @Environment(\.dismiss) private var dismiss
    @State private var editing: DDayItem?
    let id: UUID

    var body: some View {
        VStack(spacing: 0) {
            if let item = store.item(with: id) {
                GeometryReader { geo in
                    TiltingCard(card: DayCard(item: item), scale: DayCardFace.scale(in: geo.size))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(item.spokenSummary())
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                SendCardButton(item: item)
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") { editing = store.item(with: id) }
            }
        }
        .sheet(item: $editing, onDismiss: {
            // 편집 화면에서 지웠으면 카드도 없다
            if store.item(with: id) == nil { dismiss() }
        }) { item in
            if store.newDesign {
                DDayEditorView(item: item)
            } else {
                LegacyDDayEditorView(item: item)
            }
        }
    }
}

/// 손가락으로 끌면 기울고 빛이 따라 움직이는 카드. 놓으면 제자리로 돌아온다.
private struct TiltingCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState(resetTransaction: Transaction(animation: .spring(duration: 0.6, bounce: 0.35))) private var drag = CGSize.zero
    let card: DayCard
    let scale: CGFloat

    /// -1...1
    private var tilt: CGSize {
        CGSize(width: max(-1, min(1, drag.width / 160)), height: max(-1, min(1, drag.height / 160)))
    }

    var body: some View {
        let size = CGSize(width: DayCardView.size.width * scale, height: DayCardView.size.height * scale)
        DayCardFace(card: card, scale: scale)
            .overlay {
                // 기울인 쪽으로 미끄러지는 빛
                RadialGradient(colors: [.white.opacity(0.28), .white.opacity(0)],
                               center: UnitPoint(x: 0.5 + tilt.width * 0.6, y: 0.5 + tilt.height * 0.6),
                               startRadius: 0, endRadius: size.width * 0.7)
                    .clipShape(RoundedRectangle(cornerRadius: 28 * scale, style: .continuous))
                    .opacity(min(1, abs(tilt.width) + abs(tilt.height)))
                    .allowsHitTesting(false)
            }
            .rotation3DEffect(.degrees(tilt.width * 18), axis: (0, 1, 0), perspective: 0.6)
            .rotation3DEffect(.degrees(-tilt.height * 18), axis: (1, 0, 0), perspective: 0.6)
            .gesture(DragGesture(minimumDistance: 4).updating($drag) { value, state, _ in state = value.translation },
                     including: reduceMotion ? .none : .all)
    }
}
