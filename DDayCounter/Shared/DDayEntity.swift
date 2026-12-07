//
//  DDayEntity.swift
//  DDayCounter
//
//  디데이 하나를 Siri · 단축어 · 위젯 설정이 알아보는 모양으로 (앱 / 위젯 공용).
//  이름으로 찾을 수 있고("엄마 생신"), 다음 날짜 · 남은 일수를 다음 동작에 넘긴다.
//

import AppIntents
import CoreSpotlight
import CoreTransferable
import Foundation

struct DDayEntity: AppEntity, Identifiable {
    var id: UUID
    var symbol: String

    @Property(title: "Name")
    var title: String

    /// 다음에 오는 날 (매년 반복이면 올해 · 내년 중 가까운 날, 음력이면 양력으로 바꾼 날)
    @Property(title: "Date")
    var nextDate: Date

    /// 남은 날 (0 = 오늘, 음수 = 지난 날)
    @Property(title: "Days Left")
    var daysLeft: Int

    /// 화면과 같은 짧은 카운트 ("D-12", "D-DAY", "100일")
    var countText: String

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "D-Day"
    static var defaultQuery = DDayEntityQuery()

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(symbol) \(title)", subtitle: "\(countText)")
    }

    init(_ item: DDayItem, reference: Date = Date()) {
        id = item.id
        symbol = item.symbol
        countText = item.countText(reference: reference)
        title = item.title
        nextDate = item.effectiveDate(reference: reference)
        daysLeft = item.dayDifference(reference: reference)
    }
}

/// 저장소에서 디데이를 읽어 선택지로 · 이름 검색으로 내준다 (가까운 순)
struct DDayEntityQuery: EntityStringQuery {
    private func all() -> [DDayItem] { DDayStore.loadItemsForWidget() }

    func entities(for identifiers: [UUID]) async throws -> [DDayEntity] {
        all().filter { identifiers.contains($0.id) }.map { DDayEntity($0) }
    }

    func entities(matching string: String) async throws -> [DDayEntity] {
        let needle = string.trimmingCharacters(in: .whitespacesAndNewlines)
        return all()
            .filter { $0.title.localizedCaseInsensitiveContains(needle)
                || (!$0.relation.isEmpty && needle.localizedCaseInsensitiveContains($0.relation)) }
            .map { DDayEntity($0) }
    }

    func suggestedEntities() async throws -> [DDayEntity] {
        // 다가오는 날을 앞으로 (지난 날은 뒤로)
        all().map { DDayEntity($0) }
            .sorted { ($0.daysLeft < 0 ? 1 : 0, abs($0.daysLeft)) < ($1.daysLeft < 0 ? 1 : 0, abs($1.daysLeft)) }
    }
}

/// 단축어에서 글을 받는 동작으로 넘기면 "🎂 엄마 생신 · D-12 · 2026. 12. 12." 가 간다
extension DDayEntity: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation { entity in
            "\(entity.symbol) \(entity.title) · \(entity.countText) · \(entity.nextDate.formatted(date: .abbreviated, time: .omitted))"
        }
    }
}

/// Siri · Spotlight 가 이름으로 디데이를 찾는다 (iOS 18+)
@available(iOS 18.0, *)
extension DDayEntity: IndexedEntity {}
