//
//  DDayCounterApp.swift
//  DDayCounter
//
//  앱 진입점
//

import LeeoKit
import SwiftUI
import UserNotifications
import WidgetKit

@main
struct DDayCounterApp: App {
    @StateObject private var store = DDayStore.shared
    /// 새 화면(그날 뜨는 달) 미리 써 보기. 기본은 쓰던 화면이다
    @AppStorage(NewDesign.key, store: NewDesign.defaults) private var newDesign = false

    init() {
        // 백업 금고 · 사용량 기록 · 분석 싱크 · 크래시 진단 · 사용현황 스냅샷. 전부 실패해도 앱은 그대로 돈다.
        // 금고가 예약된 복원을 적용해야 하므로 저장소를 열기 전에 켠다(@StateObject 는 화면이 뜰 때 만들어진다).
        LeeoKit.bootstrap(DDayCounterSpec.self)
        UNUserNotificationCenter.current().delegate = DayReminderDelegate.shared
    }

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
            // 일주일 전 · 당일 알림도 지금 디데이들로 다시 예약한다 (→ DayReminder.swift)
            .task(id: store.items) { await DayReminder.refresh(store.items) }
            // 디데이를 하나 넣었다(편집기 · 첫 안내 어디서든) — 리뷰를 물어도 되는 때의 근거 (LeeoKit)
            .onChange(of: store.items.count) { old, new in
                if new > old { LeeoEngagement.shared.registerSignificantEvent() }
            }
            // 저장했다는 손끝 확인
            .sensoryFeedback(.success, trigger: store.items.count) { old, new in new > old }
            // 감사 · 축하 · 새 버전 안내 (LeeoKit)
            .leeoCelebrations(appName: DDayCounterSpec.displayName)
            // 디데이를 넣어 본 뒤 즐겁게 쓰는지 한 번 묻는다 (만족 → 리뷰, 아쉬움 → 의견, LeeoKit)
            .leeoSatisfactionCheck(DDayCounterSpec.self)
            // 팁 상품을 불러오고 끝나지 않은 팁을 마저 센다.
            .task { await DDayCounterSpec.tipJar.startStandalone() }
            // 가족이 링크로 보낸 음력 생일 — 앱이 깔려 있으면 링크가 여기로, 앱 클립에서 왔으면 처음 열 때 (→ ClipDay.swift)
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                if let day = ClipDay(url: activity.webpageURL) { store.keep(day) }
            }
            .task { if let day = ClipDay.takeFromClip() { store.keep(day) } }
        }
    }

    /// 화면 맨 아래 한 줄 — 새 화면을 켜 보거나 쓰던 화면으로 돌아간다
    private var designSwitch: some View {
        Button(newDesign ? LocalizedStringKey("Back to the Classic Look") : "Try the New Look") {
            newDesign.toggle()
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(newDesign ? Night.starlight : Color("LegacyAccent"))
        .frame(maxWidth: .infinity, minHeight: 44)
        .background(newDesign ? Night.sky : Color(.systemGroupedBackground))
        .accessibilityHint(newDesign ? LocalizedStringKey("Shows the screens from before the redesign") : "Previews the redesigned moon-themed screens. You can switch back anytime")
    }
}
