//
//  CalendarModeOnboardingView.swift
//  DDayCounter
//
//  앱 최초 실행 시 양력/음력 기본 달력을 선택하는 온보딩 화면
//

import SwiftUI

struct CalendarModeOnboardingView: View {
    @EnvironmentObject var store: DDayStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            VStack(spacing: 12) {
                MoonView(lunarDay: 3, size: 96)
                    .padding(.bottom, 8)
                Text("음력 계산기")
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)
                Text("어떤 달력을 기본으로 사용할까요?")
                    .font(.headline)
                    .foregroundStyle(Night.moon)
                Text("디데이를 추가할 때 기본으로 적용됩니다.\n각 디데이마다 나중에 바꿀 수 있어요.")
                    .font(.subheadline)
                    .foregroundStyle(Night.starlight)
                    .multilineTextAlignment(.center)
            }

            Spacer()

            VStack(spacing: 12) {
                Button {
                    choose(.solar)
                } label: {
                    modeLabel(title: "양력", subtitle: "일반 달력 (그레고리력)", filled: false)
                }
                .buttonStyle(.plain)

                Button {
                    choose(.lunar)
                } label: {
                    modeLabel(title: "음력", subtitle: "설·추석·음력 생일 등", filled: true)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal)

            Spacer()
        }
        .padding()
        .background(NightSkyBackground())
        .interactiveDismissDisabled(true)
    }

    /// 흰 판에 밤하늘 글자(채움) 또는 흰 테두리에 흰 글자. 둘 다 밤하늘 위 19:1
    private func modeLabel(title: String, subtitle: String, filled: Bool) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.title3.bold())
            Text(subtitle)
                .font(.caption)
        }
        .foregroundStyle(filled ? Night.sky : .white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(filled ? Color.white : Color.clear)
        .overlay(Rectangle().strokeBorder(.white, lineWidth: 1))
        .contentShape(Rectangle())
    }

    private func choose(_ mode: CalendarMode) {
        store.calendarMode = mode
        store.hasChosenCalendarMode = true
        dismiss()
    }
}

#Preview {
    CalendarModeOnboardingView().environmentObject(DDayStore.shared)
}
