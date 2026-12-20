//
//  SupportView.swift
//  DDayCounter
//
//  의견 보내기 · 리뷰 남기기 · 개인정보 처리방침 · 지원 · 백업 · 버전 — 설정 화면이 없어 목록 위 단추로 연다
//

import LeeoKit
import SwiftUI

struct SupportView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    DayReminderRows()
                } footer: {
                    Text("Reminds you a week before and on the day, lunar dates included.")
                }
                Section {
                    LeeoTipJarLink<DDayCounterSpec>(tipJar: DDayCounterSpec.tipJar)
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
