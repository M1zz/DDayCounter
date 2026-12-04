//
//  DDayCounterApp.swift
//  DDayCounter
//
//  앱 진입점
//

import SwiftUI

@main
struct DDayCounterApp: App {
    @StateObject private var store = DDayStore.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .sheet(isPresented: Binding(
                    get: { !store.hasChosenCalendarMode },
                    set: { _ in }
                )) {
                    CalendarModeOnboardingView()
                        .environmentObject(store)
                }
                // 라이트 모드에서도 밤하늘이다. 시스템 고르개 · 자판도 어두운 쪽으로 맞춘다
                .preferredColorScheme(.dark)
        }
    }
}
