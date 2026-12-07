//
//  DDayCounterApp.swift
//  DDayCounter
//
//  앱 진입점
//

import SwiftUI
import WidgetKit

@main
struct DDayCounterApp: App {
    @StateObject private var store = DDayStore.shared
    /// 새 화면(그날 뜨는 달) 미리 써 보기. 기본은 쓰던 화면이다
    @AppStorage(NewDesign.key, store: NewDesign.defaults) private var newDesign = false

    var body: some Scene {
        WindowGroup {
            Group {
                if newDesign {
                    ContentView()
                } else {
                    LegacyContentView()
                        .tint(Color("LegacyAccent"))
                }
            }
            .environmentObject(store)
            .safeAreaInset(edge: .bottom) { designSwitch }
            .sheet(isPresented: Binding(
                get: { store.showsOnboarding },
                set: { _ in }
            )) {
                CalendarModeOnboardingView()
                    .environmentObject(store)
            }
            // 새 화면은 라이트 모드에서도 밤하늘이다. 시스템 고르개 · 자판도 어두운 쪽으로 맞춘다
            .preferredColorScheme(newDesign ? .dark : nil)
            .onChange(of: newDesign) { _ in WidgetCenter.shared.reloadAllTimelines() }
            // Siri · Spotlight 가 디데이 이름을 알아듣게 색인 (바뀔 때마다)
            .task(id: store.items) { await DDaySpotlight.reindex(store.items) }
        }
    }

    /// 화면 맨 아래 한 줄 — 새 화면을 켜 보거나 쓰던 화면으로 돌아간다
    private var designSwitch: some View {
        Button(newDesign ? "예전 화면으로 돌아가기" : "새 화면 미리 써 보기") {
            newDesign.toggle()
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(newDesign ? Night.starlight : Color("LegacyAccent"))
        .frame(maxWidth: .infinity, minHeight: 44)
        .background(newDesign ? Night.sky : Color(.systemGroupedBackground))
        .accessibilityHint(newDesign ? "새로 바뀌기 전 화면을 다시 봅니다" : "달 모양으로 새로 짠 화면을 먼저 봅니다. 언제든 되돌릴 수 있어요")
    }
}
