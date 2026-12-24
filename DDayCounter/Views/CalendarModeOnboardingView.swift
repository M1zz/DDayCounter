//
//  CalendarModeOnboardingView.swift
//  DDayCounter
//
//  첫 실행 온보딩 3단계
//  1) 기본 달력(양력/음력) 고르기  2) 첫 디데이를 직접 만들어 보기(실제로 저장)  3) 위젯 놓는 법 → 시작
//  끝나거나 건너뛰면 calendarModeChosen 을 켜서 다시 띄우지 않는다.
//

import SwiftUI

struct CalendarModeOnboardingView: View {
    @EnvironmentObject var store: DDayStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Step: Int { case mode, firstDDay, widget }
    @State private var step: Step = .mode

    // 2단계 입력값
    @State private var title = ""
    @State private var symbol = "🎂"
    @State private var solarDate = Date()
    @State private var lunarMonth = KoreanLunar.components(from: Date()).month
    @State private var lunarDay = KoreanLunar.components(from: Date()).day
    @State private var repeatsYearly = true
    @State private var savedItem: DDayItem?

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                Group {
                    switch step {
                    case .mode: modeStep
                    case .firstDDay: firstDDayStep
                    case .widget: widgetStep
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(NightSkyBackground())
        // 밤하늘 위라 입력 칸 · 고르개 · 보조 글자를 어두운 쪽으로 맞춘다
        .preferredColorScheme(.dark)
        .interactiveDismissDisabled(true)
    }

    // MARK: - 머리줄 (진행 점 · 건너뛰기)

    private var header: some View {
        HStack {
            HStack(spacing: 6) {
                ForEach(0..<3) { i in
                    Capsule()
                        .fill(i <= step.rawValue ? Color.accentColor : Color.gray.opacity(0.3))
                        .frame(width: i == step.rawValue ? 20 : 8, height: 8)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Step \(step.rawValue + 1) of 3")

            Spacer()

            if step != .widget {
                Button("Skip") { finish() }
                    .font(.subheadline)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .frame(minHeight: 44)
    }

    // MARK: - 1단계: 기본 달력

    private var modeStep: some View {
        VStack(spacing: 24) {
            VStack(spacing: 12) {
                MoonView(lunarDay: 3, size: 96)
                    .padding(.bottom, 8)
                    .accessibilityHidden(true)
                Text("Lunar Calculator")
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)
                    .accessibilityAddTraits(.isHeader)
                Text("Which calendar should be the default?")
                    .font(.headline)
                    .foregroundStyle(Night.moon)
                Text("New dates start on this calendar.\nYou can change it for each date later.")
                    .font(.subheadline)
                    .foregroundStyle(Night.starlight)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 24)

            VStack(spacing: 12) {
                Button { choose(.solar) } label: {
                    modeLabel(title: "Solar", subtitle: "The everyday (Gregorian) calendar", filled: false)
                }
                .buttonStyle(.plain)

                Button { choose(.lunar) } label: {
                    modeLabel(title: "Lunar", subtitle: "Lunar New Year, Chuseok, lunar birthdays", filled: true)
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// 흰 판에 밤하늘 글자(채움) 또는 흰 테두리에 흰 글자. 둘 다 밤하늘 위 19:1
    private func modeLabel(title: LocalizedStringKey, subtitle: LocalizedStringKey, filled: Bool) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.title3.bold())
            Text(subtitle).font(.caption)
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
        let preset = presets[0]
        title = preset.title
        symbol = preset.symbol
        go(.firstDDay)
    }

    // MARK: - 2단계: 첫 디데이

    private var isLunar: Bool { store.calendarMode.isLunar }

    private var presets: [(title: String, symbol: String)] {
        isLunar
            ? [(String(localized: "Mom's Birthday"), "🎂"), (String(localized: "Dad's Birthday"), "🎁"),
               (String(localized: "Grandpa's Memorial"), "🕯️")]
            : [(String(localized: "Birthday"), "🎂"), (String(localized: "Wedding Anniversary"), "💍"),
               (String(localized: "Exam Day"), "📚")]
    }

    /// 이름이 생일 · 기념일이면 매년 반복은 늘 켜져 있다
    private var alwaysYearly: Bool { DDayItem.alwaysYearly(title: title, symbol: symbol, style: .dday) }

    /// 입력값으로 만든 디데이 — 앱의 실제 계산 코드로 D-day 와 양력 날짜를 낸다
    private var draft: DDayItem {
        let date: Date
        if isLunar {
            let year = Calendar.current.component(.year, from: Date())
            date = (repeatsYearly || alwaysYearly
                    ? KoreanLunar.anchor(month: lunarMonth, day: lunarDay, isLeap: false, from: year)
                    : KoreanLunar.occurrence(month: lunarMonth, day: lunarDay, isLeap: false, inGregorianYear: year)) ?? Date()
        } else {
            date = solarDate
        }
        return DDayItem(title: title.trimmingCharacters(in: .whitespaces), date: date,
                        colorHex: DDayPalette.colors[0], symbol: symbol,
                        repeatsYearly: repeatsYearly, isLunar: isLunar)
    }

    private var firstDDayStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text(isLunar ? LocalizedStringKey("Add your first lunar date") : "Make your first countdown")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text(isLunar ? LocalizedStringKey("Enter a lunar date and see this year's solar date right away.")
                             : "Pick a date and see how many days are left.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 10) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(presets, id: \.title) { p in presetChip(p) }
                    }
                }
                TextField("Title", text: $title)
                    .textFieldStyle(.roundedBorder)
                    .submitLabel(.done)
            }

            if isLunar {
                HStack(spacing: 0) {
                    Picker("Lunar Month", selection: $lunarMonth) {
                        ForEach(1...12, id: \.self) { Text("Month \($0)").tag($0) }
                    }
                    Picker("Lunar Day", selection: $lunarDay) {
                        ForEach(1...30, id: \.self) { Text("Day \($0)").tag($0) }
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 140)
                .clipped()
            } else {
                DatePicker("Date", selection: $solarDate, displayedComponents: .date)
                    .environment(\.locale, AppLocale.locale)
            }

            Toggle("Repeat Yearly (birthdays, anniversaries)", isOn: alwaysYearly ? .constant(true) : $repeatsYearly)
                .disabled(alwaysYearly)

            resultCard(draft)

            Button {
                let item = draft
                store.add(item)
                savedItem = item
                go(.widget)
            } label: {
                Text("Save and Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .disabled(draft.title.isEmpty)
        }
    }

    private func presetChip(_ p: (title: String, symbol: String)) -> some View {
        let selected = title == p.title
        return Button {
            title = p.title
            symbol = p.symbol
        } label: {
            Text("\(p.symbol) \(p.title)")
                .font(.subheadline)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(selected ? Color.accentColor.opacity(0.2) : Color.gray.opacity(0.1)))
                .overlay(Capsule().stroke(selected ? Color.accentColor : .clear, lineWidth: 1.5))
                .foregroundStyle(selected ? Color.accentColor : .primary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(p.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// 결과 카드 (D-n · 날짜) — 목록의 한 행과 같은 모양
    private func resultCard(_ item: DDayItem) -> some View {
        DDayRow(item: item, isPinned: false)
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(item.color.opacity(0.08)))
            .accessibilityElement(children: .combine)
    }

    // MARK: - 3단계: 위젯

    private var widgetStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Put It on Your Home Screen")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text("The widget shows the days left without opening the app.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if let savedItem {
                widgetPreview(savedItem)
                    .frame(maxWidth: .infinity)
            }

            VStack(alignment: .leading, spacing: 14) {
                howToRow(1, "Touch and hold an empty area of the Home Screen.")
                howToRow(2, "Tap Edit in the top-left corner, then Add Widget.")
                howToRow(3, "Find Lunar Calc and place it in the size you like.")
            }

            Text("You can add it to the Lock Screen too. To change which date the widget shows, swipe a row in the list.")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Button {
                finish()
            } label: {
                Text("Get Started")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
        }
    }

    /// 작은 위젯처럼 보이는 미리보기
    private func widgetPreview(_ item: DDayItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(item.symbol).font(.system(size: 28))
            Spacer(minLength: 0)
            Text(item.title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            Text(item.countText())
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(item.color)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
        .padding(16)
        .frame(width: 160, height: 160, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous)
            .fill(Color(.secondarySystemBackground)))
        .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Widget preview, \(item.title), \(item.countText())")
    }

    private func howToRow(_ n: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(n)")
                .font(.subheadline.bold())
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Circle().fill(Color.accentColor))
                .accessibilityHidden(true)
            Text(text)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - 이동 · 끝

    private func go(_ next: Step) {
        withAnimation(reduceMotion ? nil : .easeInOut) { step = next }
    }

    /// 끝까지 오거나 건너뛰면 호출. 건너뛰어도 기본 달력은 지금 값(기본 양력)으로 남는다
    private func finish() {
        store.hasChosenCalendarMode = true
        dismiss()
    }
}

#Preview {
    CalendarModeOnboardingView().environmentObject(DDayStore.shared)
}
