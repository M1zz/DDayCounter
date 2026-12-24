//
//  SupportView.swift
//  DDayCounter
//
//  요금제와 응원(응원하기 · 내 회원 카드) · 의견 보내기 · 리뷰 남기기 · 개인정보 처리방침 · 지원 · 백업 · 버전 — 설정 화면이 없어 목록 위 단추로 연다
//

import LeeoKit
import SwiftUI

struct SupportView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: DDayStore

    var body: some View {
        NavigationStack {
            List {
                // 요금제와 응원: 개발자 응원하기 → 내 회원 카드(응원한 사람은 브론즈 카드를 받는다)
                Section {
                    LeeoTipJarLink<DDayCounterSpec>(tipJar: DDayCounterSpec.tipJar)
                    LeeoMemberCardRow<DDayCounterSpec>()
                } header: {
                    Text(LeeoTipText.planSection)
                }
                Section {
                    DayReminderRows()
                } footer: {
                    Text("Choose which days to be reminded on when you edit each date. Lunar dates included.")
                }
                // 새 화면을 켜 보거나 쓰던 화면으로 돌아간다
                Section {
                    Button(store.newDesign ? LocalizedStringKey("Back to the Classic Look") : "Try the New Look") {
                        store.newDesign.toggle()
                    }
                    .accessibilityHint(store.newDesign ? LocalizedStringKey("Shows the screens from before the redesign") : "Previews the redesigned moon-themed screens. You can switch back anytime")
                }
                Section {
                    // 전부 LeeoKit 이 준다
                    LeeoSupportSection<DDayCounterSpec>()
                    LeeoShareAppLink<DDayCounterSpec>()
                    NavigationLink(LeeoRoadmapText.entry) { LeeoRoadmapView<DDayCounterSpec>() }
                }
            }
            .navigationTitle("Support")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

/// 두 화면(새 화면 · 옛 화면)이 같이 쓰는 여는 단추
struct SupportButton: View {
    @State private var isPresented = false

    var body: some View {
        Button {
            isPresented = true
        } label: {
            Image(systemName: "info.circle")
        }
        .accessibilityLabel("Support")
        .sheet(isPresented: $isPresented) { SupportView() }
    }
}
