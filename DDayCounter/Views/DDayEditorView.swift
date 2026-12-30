//
//  DDayEditorView.swift
//  DDayCounter
//
//  디데이 추가 / 편집 화면
//

import SwiftUI

struct DDayEditorView: View {
    @EnvironmentObject var store: DDayStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// nil 이면 새로 추가, 값이 있으면 편집
    let item: DDayItem?

    @State private var title: String
    @State private var date: Date
    @State private var style: DDayCountStyle
    @State private var colorHex: String
    @State private var symbol: String
    @State private var repeatsYearly: Bool
    @State private var isLunar: Bool
    @State private var relation: String
    @State private var pinToWidget: Bool

    // 음력 직접 선택용 상태 (양력 date와 동기화됨)
    @State private var lunar: LunarPick

    @State private var reminder: ReminderChoice
    @State private var notificationsDenied = false

    init(item: DDayItem?) {
        self.item = item
        let initialDate = item?.date ?? Date()
        _title = State(initialValue: item?.title ?? "")
        _date = State(initialValue: initialDate)
        _style = State(initialValue: item?.style ?? .dday)
        _colorHex = State(initialValue: item?.colorHex ?? DDayPalette.colors[0])
        _symbol = State(initialValue: item?.symbol ?? DDayPalette.symbols[0])
        // 생일 앱이므로 새로 추가할 때는 매년 반복을 기본으로 켠다
        _repeatsYearly = State(initialValue: item?.repeatsYearly ?? true)
        // 편집이면 기존 값, 새로 추가면 전역 달력 모드를 기본값으로 사용
        _isLunar = State(initialValue: item?.isLunar ?? DDayStore.shared.calendarMode.isLunar)
        _relation = State(initialValue: item?.relation ?? "")
        _pinToWidget = State(initialValue: item != nil && DDayStore.shared.pinnedID == item?.id)

        // 음력 선택 상태를 date로부터 초기화
        _lunar = State(initialValue: LunarPick(date: initialDate))
        _reminder = State(initialValue: ReminderChoice(item: item))
    }

    /// 음력 연도 선택 범위
    private var lunarYearRange: [Int] {
        let current = Calendar.current.component(.year, from: Date())
        return Array(min(current - 100, lunar.year)...max(current + 30, lunar.year))
    }

    private var isEditing: Bool { item != nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    titleField
                    calendarSwitch
                        .padding(.top, 14)
                    dateFace
                        .padding(.top, 18)
                    datePickers
                        // 옆으로 돌리기: 음력 ↔ 양력 고르개가 옆자리에서 들어온다
                        .leeoPan(isLunar ? 0 : 1)
                        .padding(.top, 12)
                        .padding(.bottom, 18)

                    line("Whose Day") {
                        TextField("", text: $relation,
                                  prompt: Text("Mom, a friend…").foregroundColor(Night.starlight))
                            .multilineTextAlignment(.trailing)
                            .font(.body.weight(.semibold))
                            .accessibilityLabel("Whose Day")
                    }
                    line("Count") {
                        Picker("Count", selection: $style) {
                            ForEach(DDayCountStyle.allCases) { s in
                                Text(s.title).tag(s)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(.white)
                    }
                    line("When It Passes") {
                        YearlyPicker(repeatsYearly: $repeatsYearly)
                            .pickerStyle(.menu)
                            .tint(.white)
                    }
                    if previewItem.dayDifference() >= 0 { reminderLines }
                    line("Pin to Widget") {
                        Toggle("Pin to Widget", isOn: $pinToWidget)
                            .labelsHidden()
                    }
                    Rectangle().fill(Night.hairline).frame(height: 1)

                    if let item, item.repeatsYearly {
                        AddToCalendarButton(item: item)
                            .font(.body.weight(.bold))
                            .foregroundStyle(Night.moon)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .padding(.top, 28)
                        Text("Adds the next 10 years to your iPhone calendar.")
                            .font(.body)
                            .foregroundStyle(Night.starlight)
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                    }

                    // 매년 음력 날은 링크로 — 받은 가족은 앱 없이 남은 날을 본다 (→ ClipDay.swift)
                    if let item, let shared = ClipDay(item: item) {
                        ShareLink(item: shared.url, message: Text(verbatim: DayCard(item: item).line)) {
                            Label("Send to Family by Link", systemImage: "square.and.arrow.up")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(Night.moon)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .padding(.top, 28)
                    }

                    if isEditing {
                        Button {
                            if let item { store.delete(item) }
                            dismiss()
                        } label: {
                            Text("Delete This Date")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(Night.coral)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .padding(.top, 36)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
                .foregroundStyle(.white)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(NightSkyBackground())
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Night.sky, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .tint(Night.starlight)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.bold)
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .tint(Night.moon)
    }

    // MARK: - 이름

    private var titleField: some View {
        VStack(spacing: 6) {
            TextField("", text: $title,
                      prompt: Text("Name (e.g. Mom's Birthday)").foregroundColor(Night.starlight))
                .font(.title2.bold())
                .accessibilityLabel("Name")
            Rectangle().fill(.white).frame(height: 2)
        }
    }

    // MARK: - 음력 · 양력

    private var calendarSwitch: some View {
        HStack(spacing: 0) {
            calendarOption("Lunar", lunar: true)
            calendarOption("Solar", lunar: false)
        }
        .overlay(Rectangle().strokeBorder(.white, lineWidth: 1))
    }

    private func calendarOption(_ label: LocalizedStringKey, lunar: Bool) -> some View {
        let on = isLunar == lunar
        return Button {
            guard isLunar != lunar else { return }
            isLunar = lunar
            if lunar { self.lunar = LunarPick(date: date) }
        } label: {
            Text(label)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(on ? Night.sky : .white)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(on ? Color.white : Color.clear)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: - 그날의 달과 올해 · 내년 날짜

    /// 음력 날짜를 넣으면 달 모양과 "올해는 12월 11일 금요일, 내년은 11월 30일 화요일" 이 바로 나온다
    private var dateFace: some View {
        let preview = previewItem
        let count = preview.countParts()
        return HStack(alignment: .center, spacing: 14) {
            MoonView(lunarDay: isLunar ? lunar.day : nil, size: 60)
            VStack(alignment: .leading, spacing: 3) {
                Text(faceDateText)
                    .font(.title3.bold())
                ForEach(Array(comingLines(preview).enumerated()), id: \.offset) { i, text in
                    Text(text)
                        .font(.subheadline.weight(i == 0 ? .bold : .regular))
                        .foregroundStyle(i == 0 ? Night.moon : Night.starlight)
                }
            }
            .textSelection(.enabled)
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 0) {
                Text(count.number)
                    .font(.title.weight(.black))
                    .monospacedDigit()
                    .foregroundStyle(Night.coral)
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : .snappy, value: count.number)
                Text(count.unit)
                    .font(.caption.weight(.semibold))
            }
            .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    /// 달 옆의 큰 날짜 (예: "11월 3일", 윤달이면 "윤4월 3일")
    private var faceDateText: String {
        if isLunar {
            return lunar.isLeap
                ? String(localized: "Leap \(lunar.month)/\(lunar.day)", comment: "Lunar month/day in a leap month, e.g. 윤4월 3일")
                : String(localized: "\(lunar.month)/\(lunar.day)", comment: "Lunar month/day, e.g. 11월 3일")
        }
        return AppLocale.string(date, ko: "M월 d일", en: "MMMMd")
    }

    /// 다가오는 날 두 번 (예: ["올해는 12월 11일 금요일 · 65번째", "내년은 11월 30일 화요일"])
    private func comingLines(_ preview: DDayItem) -> [String] {
        let cal = Calendar.current
        guard repeatsYearly else {
            var lines = [AppLocale.string(date, ko: "yyyy년 M월 d일 EEEE", en: "yMMMMdEEEE")]
            if preview.dayDifference() < 0 {
                lines.append(String(localized: "This date has passed, so it counts up. To count down to the next one, choose Next Year (D-)."))
            }
            return lines
        }
        let thisYear = cal.component(.year, from: Date())
        func dayLine(_ d: Date) -> String {
            let day = AppLocale.string(d, ko: "M월 d일 EEEE", en: "EEEEMMMMd")
            switch cal.component(.year, from: d) - thisYear {
            case 0: return String(localized: "This year: \(day)")
            case 1: return String(localized: "Next year: \(day)")
            default: return String(localized: "In \(String(cal.component(.year, from: d))): \(day)")
            }
        }
        let next = preview.effectiveDate()
        var first = dayLine(next)
        if let n = preview.nextAnniversaryCount() { first += " · \(AppLocale.ordinal(n))" }
        guard let dayAfter = cal.date(byAdding: .day, value: 1, to: next) else { return [first] }
        let following = preview.effectiveDate(reference: dayAfter)
        return [first, dayLine(following)]
    }

    // MARK: - 날짜 고르기

    @ViewBuilder
    private var datePickers: some View {
        if isLunar {
            HStack(spacing: 0) {
                Picker("Lunar Year", selection: $lunar.year) {
                    ForEach(lunarYearRange, id: \.self) { y in
                        Text("Year \(String(y))").tag(y)
                    }
                }

                Picker("Lunar Month", selection: $lunar.month) {
                    ForEach(1...12, id: \.self) { m in
                        Text("Month \(m)").tag(m)
                    }
                }

                Picker("Lunar Day", selection: $lunar.day) {
                    ForEach(1...lunar.monthLength, id: \.self) { d in
                        Text("Day \(d)").tag(d)
                    }
                }

                Spacer(minLength: 0)

                if lunar.hasLeapMonth {
                    Toggle("Leap Month", isOn: $lunar.isLeap)
                        .fixedSize()
                        .font(.subheadline)
                }
            }
            .pickerStyle(.menu)
            .tint(.white)
            .padding(.leading, -12)
            .onChange(of: lunar) { _, _ in lunarChanged() }
        } else {
            DatePicker("Date", selection: $date, displayedComponents: .date)
                .environment(\.locale, AppLocale.locale)
                .labelsHidden()
        }
    }

    // MARK: - 이 날의 알림

    @ViewBuilder
    private var reminderLines: some View {
        line("Reminder") {
            ReminderToggle(choice: $reminder, denied: $notificationsDenied)
                .labelsHidden()
        }
        if reminder.on {
            line("When to Remind") { ReminderDaysMenu(choice: $reminder) }
            if reminder.appWasOff {
                Text("This also turns on reminders for your other dates. You can turn each one off.")
                    .font(.body)
                    .foregroundStyle(Night.starlight)
                    .padding(.bottom, 14)
            }
        }
        if notificationsDenied {
            NotificationsOffButton()
                .frame(minHeight: 44)
        }
    }

    /// 가는 줄로 나눈 한 줄: 왼쪽은 무엇인지, 오른쪽은 값
    private func line<Value: View>(_ label: LocalizedStringKey, @ViewBuilder value: () -> Value) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(Night.hairline).frame(height: 1)
            HStack {
                Text(label)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Night.starlight)
                Spacer(minLength: 12)
                value()
            }
            .frame(minHeight: 52)
        }
    }

    /// 음력 선택값 → 양력 date. 그 해에 없는 날을 골랐으면 있는 날로 먼저 맞춘다(그러면 다시 불린다)
    private func lunarChanged() {
        guard lunar == lunar.settled else { return lunar = lunar.settled }
        guard let d = lunar.date, !Calendar.current.isDate(d, inSameDayAs: date) else { return }
        date = d
        DDayItem.announceConverted(date: d, repeatsYearly: repeatsYearly)
    }

    private var previewItem: DDayItem {
        DDayItem(title: title, date: date, style: style,
                 colorHex: colorHex, symbol: symbol,
                 repeatsYearly: repeatsYearly, isLunar: isLunar)
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        let trimmedRelation = relation.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        if let existing = item {
            var updated = existing
            updated.title = trimmed
            updated.date = date
            updated.style = style
            updated.colorHex = colorHex
            updated.symbol = symbol
            updated.repeatsYearly = repeatsYearly
            updated.isLunar = isLunar
            updated.relation = trimmedRelation
            updated.reminderDays = reminder.daysToSave
            store.update(updated)
            if pinToWidget {
                store.pinnedID = updated.id
            } else if store.pinnedID == updated.id {
                // 고정을 끄면 위젯은 가장 가까운 날을 보인다
                store.pinnedID = nil
            }
        } else {
            let newItem = DDayItem(title: trimmed, date: date, style: style,
                                   colorHex: colorHex, symbol: symbol,
                                   repeatsYearly: repeatsYearly, isLunar: isLunar,
                                   relation: trimmedRelation, reminderDays: reminder.daysToSave)
            store.add(newItem)
            if pinToWidget { store.pinnedID = newItem.id }
        }
        reminder.turnOnAppIfNeeded(store.items)
        dismiss()
    }
}

/// 날이 지나면 다음 해까지 셀지(D-, 기본) 지난 날을 셀지(D+). 두 편집 화면이 같이 쓴다.
struct YearlyPicker: View {
    @Binding var repeatsYearly: Bool

    var body: some View {
        Picker("When It Passes", selection: $repeatsYearly) {
            Text("Next Year (D-)").tag(true)
            Text("Keep Counting (D+)").tag(false)
        }
    }
}

extension DDayItem {
    /// 음력 날짜를 고르면 바뀐 양력 날짜와 남은 날이 화면 다른 곳에 나온다 — VoiceOver 로도 바로 들려준다.
    static func announceConverted(date: Date, repeatsYearly: Bool) {
        let preview = DDayItem(title: "", date: date, style: .dday, colorHex: "", symbol: "",
                               repeatsYearly: repeatsYearly, isLunar: true)
        let c = preview.countParts()
        let count = c.unit.isEmpty ? c.number : c.number + (AppLocale.isKorean ? "" : " ") + c.unit
        AccessibilityNotification.Announcement("\(preview.solarDateText()), \(count)").post()
    }
}

#Preview {
    DDayEditorView(item: nil).environmentObject(DDayStore.shared)
}
