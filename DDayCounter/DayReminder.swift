//
//  DayReminder.swift
//  DDayCounter
//
//  기념일마다 고른 날(기본은 일주일 전과 당일)에 부르는 알림. 기기 안에서만 예약한다(서버 없음). 무료.
//  음력 생일은 해마다 양력 날짜가 바뀌므로 반복 알림을 쓰지 않고, 다음 두 번을 날짜로 예약해 앱을 열 때마다 다시 채운다.
//

import Foundation
import UserNotifications

struct DayReminder: Equatable {
    static let onKey = "dayReminder.on"
    /// 자정부터 센 분.
    static let timeKey = "dayReminder.minutes"
    static let defaultMinutes = 9 * 60
    private static let idPrefix = "dayReminder."
    /// 한 앱이 예약할 수 있는 알림은 64개까지다.
    private static let limit = 60

    /// 고를 수 있는 날: 당일 · 하루 전 · 사흘 전 · 일주일 전 · 이 주 전 · 한 달 전
    static let choices = [0, 1, 3, 7, 14, 30]

    let item: DDayItem
    /// 그날 (양력)
    let day: Date
    /// 며칠 전인지 (0 = 당일)
    let daysBefore: Int
    let fire: Date

    /// 앞으로 부를 것을 가까운 순으로. 다가오는 날이 없는 디데이(지난 날 · 며칠째 세기)는 빠진다.
    static func plan(_ items: [DDayItem], after now: Date, minutes: Int, calendar: Calendar = .current) -> [DayReminder] {
        let today = calendar.startOfDay(for: now)
        return items.flatMap { item -> [DayReminder] in
            var days = [calendar.startOfDay(for: item.effectiveDate(reference: now))]
            if item.repeatsYearly, let after = calendar.date(byAdding: .day, value: 1, to: days[0]) {
                days.append(calendar.startOfDay(for: item.effectiveDate(reference: after)))
            }
            return days.filter { $0 >= today }.flatMap { day in
                item.reminderDays.compactMap { before in
                    guard let date = calendar.date(byAdding: .day, value: -before, to: day),
                          let fire = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: date),
                          fire > now else { return nil }
                    return DayReminder(item: item, day: day, daysBefore: before, fire: fire)
                }
            }
        }
        .sorted { $0.fire < $1.fire }
    }

    /// 알림을 켜도 되는지 묻는다. 이미 답한 뒤에는 묻지 않고 그 답을 준다.
    static func askPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    private var message: String {
        let date = day.formatted(.dateTime.month(.wide).day().weekday(.wide))
        return switch daysBefore {
        case 0: String(localized: "It's today.")
        case 1: String(localized: "It's tomorrow: \(date).")
        case 7: String(localized: "One week to go: \(date).")
        default: String(localized: "\(daysBefore) days to go: \(date).")
        }
    }

    /// 켜져 있으면 지금 디데이들로 다시 예약하고, 꺼져 있으면 지운다.
    @MainActor static func refresh(_ items: [DDayItem]) async {
        let center = UNUserNotificationCenter.current()
        let old = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(idPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: old)
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: onKey) else { return }
        let minutes = defaults.object(forKey: timeKey) as? Int ?? defaultMinutes

        for reminder in plan(items, after: .now, minutes: minutes).prefix(limit) {
            // 그사이 디데이가 또 바뀌었으면 새로 시작한 쪽이 채운다
            if Task.isCancelled { return }
            let content = UNMutableNotificationContent()
            content.title = "\(reminder.item.symbol) \(reminder.item.title)"
            content.body = reminder.message
            content.sound = .default
            let when = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.fire)
            try? await center.add(UNNotificationRequest(
                identifier: "\(idPrefix)\(reminder.item.id).\(Int(reminder.day.timeIntervalSince1970)).\(reminder.daysBefore)",
                content: content, trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false)))
        }
    }
}

/// 앱이 앞에 있어도 배너를 보인다. 누르면 앱이 열린다.
final class DayReminderDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = DayReminderDelegate()

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
