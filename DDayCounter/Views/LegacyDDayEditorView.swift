//
//  LegacyDDayEditorView.swift
//  DDayCounter
//
//  디데이 추가 / 편집 화면
//

//  ⚠️ 옛 화면 — 새 디자인(그날 뜨는 달)을 모두에게 내는 배포에서 이 파일을 지운다.
//

import SwiftUI

struct LegacyDDayEditorView: View {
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
        _pinToWidget = State(initialValue: false)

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
            Form {
                Section {
                    TextField("Title (e.g. Exam Day, Our Anniversary)", text: $title)
                    Picker("Calendar", selection: $isLunar) {
                        Text("Solar").tag(false)
                        Text("Lunar").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: isLunar) { _, nowLunar in
                        if nowLunar { lunar = LunarPick(date: date) }
                    }
                    .onChange(of: lunar) { _, _ in lunarChanged() }

                    if isLunar {
                        lunarDatePickers
                    } else {
                        DatePicker("Date", selection: $date, displayedComponents: .date)
                            .environment(\.locale, AppLocale.locale)
                    }

                    Toggle("Repeat Yearly (birthdays, anniversaries)", isOn: alwaysYearly ? .constant(true) : $repeatsYearly)
                        .disabled(alwaysYearly)

                    nextOccurrenceRow
                } header: {
                    Text("Details")
                } footer: {
                    if isLunar {
                        Text("Saved as a lunar date.\nWith Repeat Yearly on, it follows the same lunar date every year. (The solar date changes each year.)")
                            .fixedSize(horizontal: false, vertical: true)
                            .lineSpacing(3)
                    }
                }

                if previewItem.dayDifference() >= 0 { reminderSection }

                relationSection

                Section("Count Style") {
                    Picker("Style", selection: $style) {
                        ForEach(DDayCountStyle.allCases) { s in
                            Text(s.title).tag(s)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text(previewText)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle((Color(hex: colorHex) ?? .accentColor).readable)
                        .contentTransition(.numericText())
                        .animation(reduceMotion ? nil : .snappy, value: previewText)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 4)
                }

                Section("Icon") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(DDayPalette.symbols, id: \.self) { s in
                                Button { symbol = s } label: {
                                    Text(s)
                                        .font(.system(size: 26))
                                        .frame(width: 44, height: 44)
                                        .background(
                                            Circle().fill(symbol == s
                                                          ? (Color(hex: colorHex) ?? .accentColor).opacity(0.2)
                                                          : Color.gray.opacity(0.1))
                                        )
                                        .overlay(
                                            Circle().stroke(symbol == s
                                                            ? (Color(hex: colorHex) ?? .accentColor)
                                                            : .clear, lineWidth: 2)
                                        )
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(symbol == s ? .isSelected : [])
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("Color") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(DDayPalette.colors, id: \.self) { hex in
                                Button { colorHex = hex } label: {
                                    Circle()
                                        .fill(Color(hex: hex) ?? .accentColor)
                                        .frame(width: 34, height: 34)
                                        .overlay(
                                            Circle().stroke(.primary, lineWidth: colorHex == hex ? 3 : 0)
                                                .padding(2)
                                        )
                                        .frame(width: 44, height: 44)
                                        .contentShape(Circle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(DDayPalette.name(ofColor: hex))
                                .accessibilityAddTraits(colorHex == hex ? .isSelected : [])
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section {
                    Toggle("Pin This Date to the Widget", isOn: $pinToWidget)
                } footer: {
                    Text("When on, Home and Lock Screen widgets show this date by default.")
                }

                if let item, item.repeatsYearly {
                    Section {
                        AddToCalendarButton(item: item)
                    } footer: {
                        Text("Adds the next 10 years to your iPhone calendar.")
                    }
                }

                // 매년 음력 날은 링크로 — 받은 가족은 앱 없이 남은 날을 본다 (→ ClipDay.swift)
                if let item, let shared = ClipDay(item: item) {
                    Section {
                        ShareLink(item: shared.url, message: Text(verbatim: DayCard(item: item).line)) {
                            Label("Send to Family by Link", systemImage: "square.and.arrow.up")
                        }
                    } footer: {
                        Text("Family can see the days left without the app.")
                    }
                }

                if isEditing {
                    Section {
                        Button(role: .destructive) {
                            if let item { store.delete(item) }
                            dismiss()
                        } label: {
                            Label("Delete", systemImage: "trash")
                                .frame(maxWidth: .infinity, alignment: .center)
                        }
                    }
                }
            }
            .navigationTitle(isEditing ? LocalizedStringKey("Edit Date") : "Add a Date")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .tint(Color("LegacyAccent"))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    // MARK: - 다음 생일 안내

    /// 입력한 생년월일(또는 음력 월일)로 계산한 다음 생일을 바로 보여준다
    @ViewBuilder
    private var nextOccurrenceRow: some View {
        let preview = previewItem
        if preview.repeatsYearly {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(nextOccurrenceLabel)
                        .foregroundStyle(Color.subText)
                    Spacer()
                    Text(preview.countText())
                        .font(.headline)
                        .foregroundStyle((Color(hex: colorHex) ?? .accentColor).readable)
                        .contentTransition(.numericText())
                        .animation(reduceMotion ? nil : .snappy, value: preview.countText())
                }
                Text(preview.solarDateText())
                    .font(.body.weight(.semibold))
                    .textSelection(.enabled)
                if let detail = nextOccurrenceDetail(preview) {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(Color.subText)
                }
            }
            .padding(.vertical, 2)
            .accessibilityElement(children: .combine)
        } else if preview.dayDifference() < 0 {
            Text("This date has passed. If it's a birthday, turn on Repeat Yearly to see the next one.")
                .font(.footnote)
                .foregroundStyle(Color.subText)
        }
    }

    private var nextOccurrenceLabel: String {
        let t = title
        let isBirthday = t.contains("생일") || t.contains("생신") || t.localizedCaseInsensitiveContains("birthday")
        return isBirthday ? String(localized: "Next Birthday") : String(localized: "Next Occurrence")
    }

    /// 예: "음력 3월 5일 · 67번째"
    private func nextOccurrenceDetail(_ preview: DDayItem) -> String? {
        var parts: [String] = []
        if let lunar = preview.lunarText() { parts.append(lunar) }
        if let n = preview.nextAnniversaryCount() { parts.append(AppLocale.ordinal(n)) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    // MARK: - 이 날의 알림

    private var reminderSection: some View {
        Section {
            ReminderToggle(choice: $reminder, denied: $notificationsDenied)
            if reminder.on {
                LabeledContent("When to Remind") { ReminderDaysMenu(choice: $reminder) }
            }
            if notificationsDenied { NotificationsOffButton() }
        } footer: {
            if reminder.on && reminder.appWasOff {
                Text("This also turns on reminders for your other dates. You can turn each one off.")
            }
        }
    }

    // MARK: - 관계 선택 UI

    private var relationSection: some View {
        Section {
            TextField("Type your own (e.g. Mom, Friend)", text: $relation)
            ForEach(DDayRelation.groups) { group in
                VStack(alignment: .leading, spacing: 6) {
                    Text(group.title)
                        .font(.caption)
                        .foregroundStyle(Color.subText)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(group.relations, id: \.self) { r in
                                relationChip(r)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        } header: {
            Text("Relationship")
        } footer: {
            Text("Note whose day it is and it shows in the list and on widgets. Leave it blank to hide it.")
        }
    }

    private func relationChip(_ r: String) -> some View {
        let selected = relation.trimmingCharacters(in: .whitespaces) == r
        let tint = Color(hex: colorHex) ?? .accentColor
        return Button {
            // 선택된 칩을 다시 누르면 해제
            relation = selected ? "" : r
        } label: {
            Text(r)
                .font(.subheadline)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(selected ? tint.opacity(0.2) : Color.gray.opacity(0.1)))
                .overlay(Capsule().stroke(selected ? tint : .clear, lineWidth: 1.5))
                .foregroundStyle(selected ? tint.readable : .primary)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - 음력 날짜 선택 UI

    @ViewBuilder
    private var lunarDatePickers: some View {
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

        if lunar.hasLeapMonth {
            Toggle("Leap Month", isOn: $lunar.isLeap)
        }

        HStack {
            Text("Solar")
                .foregroundStyle(Color.subText)
            Spacer()
            Text(solarDateString)
                .foregroundStyle((Color(hex: colorHex) ?? .accentColor).readable)
                .textSelection(.enabled)
        }
        .font(.subheadline)
    }

    private var solarDateString: String {
        AppLocale.string(date, ko: "yyyy년 M월 d일 (E)", en: "yMMMdEEE")
    }

    /// 음력 선택값 → 양력 date. 그 해에 없는 날을 골랐으면 있는 날로 먼저 맞춘다(그러면 다시 불린다)
    private func lunarChanged() {
        guard lunar == lunar.settled else { return lunar = lunar.settled }
        guard let d = lunar.date, !Calendar.current.isDate(d, inSameDayAs: date) else { return }
        date = d
        DDayItem.announceConverted(date: d, repeatsYearly: previewItem.repeatsYearly)
    }

    /// 이름이 생일 · 기념일이면 매년 반복은 늘 켜져 있다
    private var alwaysYearly: Bool { DDayItem.alwaysYearly(title: title, symbol: symbol, style: style) }

    private var previewItem: DDayItem {
        DDayItem(title: title, date: date, style: style,
                 colorHex: colorHex, symbol: symbol,
                 repeatsYearly: repeatsYearly, isLunar: isLunar)
    }

    private var previewText: String { previewItem.countText() }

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
            updated.repeatsYearly = previewItem.repeatsYearly
            updated.isLunar = isLunar
            updated.relation = trimmedRelation
            updated.reminderDays = reminder.daysToSave
            store.update(updated)
            if pinToWidget { store.pinnedID = updated.id }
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

#Preview {
    LegacyDDayEditorView(item: nil).environmentObject(DDayStore.shared)
}

/// 디데이에 붙일 수 있는 관계 프리셋 (직접 입력도 가능)
enum DDayRelation {
    struct Group: Identifiable {
        let title: String
        let relations: [String]
        var id: String { title }
    }

    /// 화면 언어의 호칭 (한국어 호칭은 영어로 하나씩 옮겨지지 않아 따로 둔다)
    static var groups: [Group] { AppLocale.isKorean ? korean : english }

    private static let english: [Group] = [
        Group(title: String(localized: "Family"), relations: [
            "Mom", "Dad", "Grandma", "Grandpa", "Wife", "Husband", "Son", "Daughter",
            "Brother", "Sister", "Aunt", "Uncle", "Mother-in-law", "Father-in-law", "Grandchild"
        ]),
        Group(title: String(localized: "Others"), relations: [
            "Partner", "Friend", "Coworker", "Teacher", "Pet"
        ])
    ]

    private static let korean: [Group] = [
        Group(title: String(localized: "Family"), relations: [
            "엄마", "아빠", "할머니", "할아버지", "외할머니", "외할아버지",
            "아내", "남편", "아들", "딸",
            "형", "오빠", "누나", "언니", "동생",
            "이모", "고모", "삼촌", "외삼촌",
            "시어머니", "시아버지", "장모님", "장인어른", "손주"
        ]),
        Group(title: String(localized: "Others"), relations: [
            "연인", "친구", "동료", "선배", "후배", "선생님", "반려동물"
        ])
    ]
}
