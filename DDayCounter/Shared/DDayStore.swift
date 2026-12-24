//
//  DDayStore.swift
//  DDayCounter
//
//  App Group 공유 저장소 - 앱에서 저장한 디데이를 위젯이 함께 읽습니다.
//

import Foundation
import OSLog
import WidgetKit

/// 앱과 위젯이 공유하는 상수
enum AppGroup {
    /// App Group ID. Xcode의 Signing & Capabilities > App Groups 값과 반드시 동일해야 합니다.
    static let identifier = "group.com.leeo.DDayCounter"
    /// UserDefaults 저장 키
    static let storageKey = "ddayItems"
    /// 위젯이 표시할 대표 디데이 id 저장 키
    static let pinnedKey = "pinnedDDayID"
    /// 전역 달력 모드(양력/음력) 저장 키
    static let calendarModeKey = "calendarMode"
    /// 앱 최초 실행 시 달력 모드 선택을 마쳤는지 여부 저장 키
    static let calendarModeChosenKey = "calendarModeChosen"
    /// 읽지 못한 디데이 원본을 지우지 않고 남겨 두는 키 (다음 버전이 읽거나 백업에서 되찾을 수 있게)
    static let unreadableKey = "ddayItems.unreadable"
}

/// 디데이 데이터를 관리하고 App Group UserDefaults에 영속화하는 저장소
final class DDayStore: ObservableObject {

    static let shared = DDayStore()
    private static let log = Logger(subsystem: "com.leeo.DDayCounter", category: "store")

    @Published var items: [DDayItem] = [] {
        didSet { persist() }
    }

    /// 위젯 기본 표시용으로 고정한 디데이 id
    @Published var pinnedID: UUID? {
        didSet {
            defaults?.set(pinnedID?.uuidString, forKey: AppGroup.pinnedKey)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    /// 전역 달력 모드 (새 디데이의 기본 양력/음력 값을 결정)
    @Published var calendarMode: CalendarMode = .solar {
        didSet { defaults?.set(calendarMode.rawValue, forKey: AppGroup.calendarModeKey) }
    }

    /// 최초 실행 시 달력 모드 선택 완료 여부 (온보딩 표시 제어)
    @Published var hasChosenCalendarMode: Bool = false {
        didSet { defaults?.set(hasChosenCalendarMode, forKey: AppGroup.calendarModeChosenKey) }
    }

    /// 새 화면(그날 뜨는 달) 미리 써 보기. 기본은 쓰던 화면이다.
    /// 열쇠 이름에 점이 있어 @AppStorage 는 다른 화면의 변화를 알아채지 못한다 — 여기 한 곳에서 알린다
    @Published var newDesign = NewDesign.isOn {
        didSet {
            NewDesign.defaults.set(newDesign, forKey: NewDesign.key)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    private let defaults = UserDefaults(suiteName: AppGroup.identifier)

    private init() {
        load()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-ScreenshotSeed") { seedForScreenshots() }
        #endif
    }

    #if DEBUG
    /// 스토어 스크린샷용 예시 데이터 (디버그 빌드에서 -ScreenshotSeed 로만)
    private func seedForScreenshots() {
        func lunar(_ y: Int, _ m: Int, _ d: Int) -> Date {
            KoreanLunar.occurrence(month: m, day: d, isLeap: false, inGregorianYear: y) ?? Date()
        }
        func solar(_ y: Int, _ m: Int, _ d: Int) -> Date {
            Calendar.current.date(from: DateComponents(year: y, month: m, day: d)) ?? Date()
        }
        // 화면 언어대로 (한국어 · 영어 스크린샷)
        func t(_ ko: String, _ en: String) -> String { AppLocale.isKorean ? ko : en }
        let mom = DDayItem(title: t("엄마 생신", "Mom's Birthday"), date: lunar(1962, 11, 3), colorHex: "#FF6B6B", symbol: "🎂",
                           repeatsYearly: true, isLunar: true, relation: t("엄마", "Mom"))
        items = [
            mom,
            DDayItem(title: t("할아버지 제사", "Grandpa's Memorial"), date: lunar(2015, 12, 20), colorHex: "#7950F2", symbol: "🕯️",
                     repeatsYearly: true, isLunar: true, relation: t("할아버지", "Grandpa")),
            DDayItem(title: t("아빠 생신", "Dad's Birthday"), date: lunar(1959, 2, 14), colorHex: "#4C6EF5", symbol: "🎁",
                     repeatsYearly: true, isLunar: true, relation: t("아빠", "Dad")),
            DDayItem(title: t("결혼기념일", "Wedding Anniversary"), date: solar(2019, 4, 27), colorHex: "#F59F00", symbol: "💍",
                     repeatsYearly: true, relation: t("아내", "Wife")),
            DDayItem(title: t("할머니 생신", "Grandma's Birthday"), date: lunar(1938, 8, 9), colorHex: "#12B886", symbol: "🌸",
                     repeatsYearly: true, isLunar: true, relation: t("할머니", "Grandma"))
        ]
        pinnedID = mom.id
        calendarMode = .lunar
        hasChosenCalendarMode = !ProcessInfo.processInfo.arguments.contains("-ScreenshotOnboarding")
    }
    #endif

    // MARK: - CRUD

    func add(_ item: DDayItem) {
        items.append(item)
        if pinnedID == nil { pinnedID = item.id }
    }

    /// 가족이 링크로 보낸 음력 생일을 간직한다 — 같은 이름 · 같은 음력 날이 이미 있으면 그대로 둔다 (→ ClipDay.swift)
    func keep(_ day: ClipDay) {
        guard !items.contains(where: { ClipDay(item: $0) == day }), let item = day.item() else { return }
        add(item)
    }

    func update(_ item: DDayItem) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[idx] = item
    }

    func delete(at offsets: IndexSet) {
        let removed = offsets.map { items[$0].id }
        items.remove(atOffsets: offsets)
        if let pinned = pinnedID, removed.contains(pinned) {
            pinnedID = items.first?.id
        }
    }

    func delete(_ item: DDayItem) {
        items.removeAll { $0.id == item.id }
        if pinnedID == item.id { pinnedID = items.first?.id }
    }

    func item(with id: UUID?) -> DDayItem? {
        guard let id else { return nil }
        return items.first { $0.id == id }
    }

    /// 위젯이 표시할 대표 디데이 (고정된 것이 없으면 가장 임박한 순)
    var pinnedOrFirst: DDayItem? {
        if let pinned = item(with: pinnedID) { return pinned }
        return sortedByUpcoming.first
    }

    /// 남은 일수 기준 정렬 (지난 것은 뒤로)
    var sortedByUpcoming: [DDayItem] {
        // 음력 변환이 무거워 비교마다 다시 세지 않고 항목마다 한 번만 센다 (body 에서 불린다)
        items.map { ($0, $0.dayDifference()) }
            .sorted { a, b in
                let (da, db) = (a.1, b.1)
                // 미래(>=0)를 앞으로, 그 안에서는 가까운 순
                let aFuture = da >= 0
                let bFuture = db >= 0
                if aFuture != bFuture { return aFuture }
                if aFuture { return da < db }
                return da > db
            }
            .map(\.0)
    }

    // MARK: - 영속화

    private func persist() {
        guard let defaults else { return }
        do {
            defaults.set(try JSONEncoder().encode(items), forKey: AppGroup.storageKey)
        } catch {
            Self.log.error("디데이 저장 실패: \(error.localizedDescription, privacy: .public)")
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func load() {
        guard let defaults else { return }
        if let data = defaults.data(forKey: AppGroup.storageKey) {
            do {
                items = try JSONDecoder().decode([DDayItem].self, from: data)
            } catch {
                // 못 읽은 원본은 따로 남긴다 — 빈 목록이 저장되며 덮어써도 기록은 사라지지 않는다.
                // 먼저 남긴 원본이 있으면 그것을 지킨다(그 뒤 저장된 것은 빈 목록일 테니).
                Self.log.error("디데이를 읽지 못해 원본을 보존: \(error.localizedDescription, privacy: .public)")
                if defaults.data(forKey: AppGroup.unreadableKey) == nil {
                    defaults.set(data, forKey: AppGroup.unreadableKey)
                }
            }
        }
        if let str = defaults.string(forKey: AppGroup.pinnedKey) {
            pinnedID = UUID(uuidString: str)
        }
        if let modeStr = defaults.string(forKey: AppGroup.calendarModeKey),
           let mode = CalendarMode(rawValue: modeStr) {
            calendarMode = mode
        }
        // 디데이가 이미 있는 기존 사용자는 온보딩을 본 것으로 둔다
        hasChosenCalendarMode = defaults.bool(forKey: AppGroup.calendarModeChosenKey) || !items.isEmpty
        #if DEBUG
        // `-ForceOnboarding`: 쓰던 사람이어도 안내를 띄운다. 출시 빌드에는 없다.
        if ProcessInfo.processInfo.arguments.contains("-ForceOnboarding") { hasChosenCalendarMode = false }
        #endif
    }

    /// 첫 실행 온보딩을 띄울지. 스크린샷 · 데모 · 테스트로 켠 실행에서는 띄우지 않는다(저장은 안 건드림)
    var showsOnboarding: Bool {
        guard !hasChosenCalendarMode else { return false }
        let info = ProcessInfo.processInfo
        if info.arguments.contains("-ScreenshotOnboarding") { return true }
        let automated = info.environment["XCTestConfigurationFilePath"] != nil
            || info.arguments.contains { $0.hasPrefix("-Screenshot") || $0.hasPrefix("-Demo") || $0 == "-UITest" }
        return !automated
    }

    // MARK: - 위젯 전용 읽기 (익스텐션에서 사용)

    /// 위젯 프로세스에서 저장된 디데이를 읽어옵니다.
    static func loadItemsForWidget() -> [DDayItem] {
        guard let defaults = UserDefaults(suiteName: AppGroup.identifier),
              let data = defaults.data(forKey: AppGroup.storageKey),
              let decoded = try? JSONDecoder().decode([DDayItem].self, from: data) else {
            return []
        }
        return decoded
    }

    static func loadPinnedIDForWidget() -> UUID? {
        guard let defaults = UserDefaults(suiteName: AppGroup.identifier),
              let str = defaults.string(forKey: AppGroup.pinnedKey) else { return nil }
        return UUID(uuidString: str)
    }
}
