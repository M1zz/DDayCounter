//
//  CalendarExport.swift
//  DDayCounter
//
//  매년 돌아오는 날을 아이폰 캘린더에 앞으로 10년 치 넣는다. 음력은 캘린더의 반복 일정으로 만들 수 없어 해마다 하나씩 넣는다.
//  쓰기 권한만 받는다 — 앱은 캘린더를 읽지 못하므로, 넣은 날은 기억해 두었다가 다시 넣기 전에 묻는다.
//

import EventKit
import LeeoKit
import SwiftUI

enum CalendarExport {
    static let years = 10
    private static let addedKey = "calendarExport.added"

    /// 다가오는 날부터 해마다 하나씩
    static func days(_ item: DDayItem, from now: Date = Date(), count: Int = years) -> [Date] {
        let cal = Calendar.current
        var days: [Date] = []
        var reference = now
        while days.count < count {
            let day = cal.startOfDay(for: item.effectiveDate(reference: reference))
            days.append(day)
            guard let next = cal.date(byAdding: .day, value: 1, to: day) else { break }
            reference = next
        }
        return days
    }

    enum Outcome { case added, denied, failed }

    @MainActor static func add(_ item: DDayItem) async -> Outcome {
        let store = EKEventStore()
        guard (try? await store.requestWriteOnlyAccessToEvents()) == true else { return .denied }
        do {
            for day in days(item) {
                let event = EKEvent(eventStore: store)
                event.calendar = store.defaultCalendarForNewEvents
                event.title = "\(item.symbol) \(item.title)"
                event.notes = item.isLunar ? KoreanLunar.lunarString(from: day) : nil
                event.isAllDay = true
                event.startDate = day
                event.endDate = day
                try store.save(event, span: .thisEvent, commit: false)
            }
            try store.commit()
        } catch {
            return .failed
        }
        var added = UserDefaults.standard.dictionary(forKey: addedKey) ?? [:]
        added[item.id.uuidString] = signature(item)
        UserDefaults.standard.set(added, forKey: addedKey)
        return .added
    }

    /// 지금 이 이름 · 이 날짜 그대로 이미 넣었는지. 날짜를 고치면 다시 넣을 수 있다.
    static func hasAdded(_ item: DDayItem) -> Bool {
        UserDefaults.standard.dictionary(forKey: addedKey)?[item.id.uuidString] as? String == signature(item)
    }

    private static func signature(_ item: DDayItem) -> String {
        "\(item.title)|\(item.date.timeIntervalSince1970)|\(item.isLunar)"
    }
}

/// 편집 화면의 "아이폰 캘린더에 넣기" 단추
struct AddToCalendarButton: View {
    let item: DDayItem

    @State private var added = false
    /// 캘린더에 넣는 동안 — 단추 그림이 기다림을 보여 준다
    @State private var adding = false
    @State private var asksAgain = false
    @State private var problem: CalendarExport.Outcome?

    var body: some View {
        Button {
            if added { asksAgain = true } else { add() }
        } label: {
            Label {
                Text(added ? LocalizedStringKey("Added to Calendar") : "Add to iPhone Calendar")
            } icon: {
                LeeoPhaseIcon(adding ? .loading : added ? .done : .idle, idle: "calendar.badge.plus")
            }
        }
        .onAppear { added = CalendarExport.hasAdded(item) }
        .sensoryFeedback(.success, trigger: added) { old, new in !old && new && problem == nil }
        .confirmationDialog("Already in your calendar. Add it again?", isPresented: $asksAgain, titleVisibility: .visible) {
            Button("Add Again") { add() }
        }
        .alert(problem == .denied ? LocalizedStringKey("Calendar access is off. Turn it on in Settings.")
                                  : "Couldn't add to your calendar. Please try again.",
               isPresented: Binding { problem != nil } set: { if !$0 { problem = nil } }) {
            if problem == .denied {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
            }
            Button("OK", role: .cancel) {}
        }
    }

    private func add() {
        Task {
            adding = true
            let outcome = await CalendarExport.add(item)
            adding = false
            if outcome == .added { added = true } else { problem = outcome }
        }
    }
}
