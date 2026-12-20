//
//  DayReminderRows.swift
//  DDayCounter
//
//  기념일 알림 스위치 하나 + 시각. 처음 켤 때 권한을 묻고, 막혀 있으면 설정 앱으로 가는 한 줄을 보인다.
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
                        let granted = (try? await UNUserNotificationCenter.current()
                            .requestAuthorization(options: [.alert, .sound])) ?? false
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
            Button("Notifications are off. Turn them on in Settings.") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            .font(.footnote)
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
