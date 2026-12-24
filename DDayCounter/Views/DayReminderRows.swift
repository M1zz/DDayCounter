//
//  DayReminderRows.swift
//  DDayCounter
//
//  설정의 기념일 알림 스위치 하나 + 시각, 그리고 편집 화면에서 그날만의 알림을 고르는 줄. 처음 켤 때 권한을 묻고, 막혀 있으면 설정 앱으로 가는 한 줄을 보인다.
//

import SwiftUI
import UserNotifications

struct DayReminderRows: View {
    @EnvironmentObject private var store: DDayStore
    @AppStorage(DayReminder.onKey) private var on = false
    @AppStorage(DayReminder.timeKey) private var minutes = DayReminder.defaultMinutes
    @State private var denied = false

    var body: some View {
        Toggle("Day Reminders", isOn: $on)
            .onChange(of: on) { _, isOn in
                Task {
                    if isOn {
                        let granted = await DayReminder.askPermission()
                        denied = !granted
                        if !granted { on = false }
                    }
                    await DayReminder.refresh(store.items)
                }
            }
            .task {
                let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
                denied = on && status == .denied
            }
        if on {
            DatePicker("Time", selection: time, displayedComponents: .hourAndMinute)
        }
        if denied {
            NotificationsOffButton()
        }
    }

    private var time: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
        } set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            Task { await DayReminder.refresh(store.items) }
        }
    }
}

struct NotificationsOffButton: View {
    var body: some View {
        Button("Notifications are off. Turn them on in Settings.") {
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        }
        .font(.body)
    }
}

// MARK: - 기념일 하나의 알림 (편집 화면)

/// 편집 화면에서 고르는 그날만의 알림. 저장을 눌러야 반영된다.
struct ReminderChoice: Equatable {
    private(set) var on: Bool
    private(set) var days: Set<Int>
    /// 앱 전체 알림이 꺼진 채로 열렸다 — 여기서 켜면 함께 켜진다
    let appWasOff: Bool
    private let original: Set<Int>

    init(item: DDayItem?, appOn: Bool = UserDefaults.standard.bool(forKey: DayReminder.onKey)) {
        original = item?.reminderDays ?? DDayItem.defaultReminderDays
        days = original.isEmpty ? DDayItem.defaultReminderDays : original
        on = appOn && !original.isEmpty
        appWasOff = !appOn
    }

    mutating func turn(_ isOn: Bool) { on = isOn }

    /// 하루를 넣고 뺀다. 마지막 하나를 빼면 알림이 꺼진다.
    mutating func toggle(_ day: Int) {
        if days == [day] {
            on = false
        } else {
            days.formSymmetricDifference([day])
        }
    }

    /// 기념일에 저장할 값. 앱 전체 알림이 꺼져 있어 꺼짐으로 보인 것뿐이면 원래 고른 날을 지킨다.
    var daysToSave: Set<Int> {
        if on { return days }
        return appWasOff ? original : []
    }

    /// 앱 전체 알림이 꺼져 있었는데 여기서 켰으면 함께 켠다. 저장한 뒤에 부른다.
    @MainActor func turnOnAppIfNeeded(_ items: [DDayItem]) {
        guard on, appWasOff else { return }
        UserDefaults.standard.set(true, forKey: DayReminder.onKey)
        Task { await DayReminder.refresh(items) }
    }

    /// 예: "일주일 전, 당일" (먼저 오는 것부터)
    var summary: String {
        days.sorted(by: >).map(Self.label).joined(separator: ", ")
    }

    static func label(_ day: Int) -> String {
        switch day {
        case 0: String(localized: "On the day")
        case 1: String(localized: "1 day before")
        case 7: String(localized: "1 week before")
        case 14: String(localized: "2 weeks before")
        case 30: String(localized: "30 days before")
        default: String(localized: "\(day) days before")
        }
    }
}

/// 이 날 알림을 켜고 끄는 스위치. 처음 켤 때 권한을 묻는다.
struct ReminderToggle: View {
    @Binding var choice: ReminderChoice
    @Binding var denied: Bool

    var body: some View {
        Toggle("Reminder", isOn: Binding {
            choice.on
        } set: { isOn in
            choice.turn(isOn)
            guard isOn else { return }
            Task {
                denied = !(await DayReminder.askPermission())
                if denied { choice.turn(false) }
            }
        })
        .task {
            // 켜 뒀는데 설정 앱에서 막아 놓았으면 알려 준다
            let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
            if choice.on && status == .denied { denied = true }
        }
    }
}

/// 며칠 전에 받을지 여럿 고르는 메뉴. 고르는 동안 닫히지 않는다.
struct ReminderDaysMenu: View {
    @Binding var choice: ReminderChoice

    var body: some View {
        Menu {
            ForEach(DayReminder.choices, id: \.self) { day in
                Toggle(ReminderChoice.label(day), isOn: Binding {
                    choice.days.contains(day)
                } set: { _ in
                    choice.toggle(day)
                })
            }
            .menuActionDismissBehavior(.disabled)
        } label: {
            Text(choice.summary)
                .font(.body.weight(.semibold))
                .multilineTextAlignment(.trailing)
        }
        .accessibilityLabel("When to Remind")
        .accessibilityValue(choice.summary)
    }
}
