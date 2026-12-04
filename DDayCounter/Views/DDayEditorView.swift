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
    @State private var lunarYear: Int
    @State private var lunarMonth: Int
    @State private var lunarDay: Int
    @State private var lunarIsLeap: Bool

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
        let lunar = KoreanLunar.components(from: initialDate)
        _lunarYear = State(initialValue: Calendar.current.component(.year, from: initialDate))
        _lunarMonth = State(initialValue: lunar.month == 0 ? 1 : lunar.month)
        _lunarDay = State(initialValue: lunar.day == 0 ? 1 : lunar.day)
        _lunarIsLeap = State(initialValue: lunar.isLeap)
    }

    /// 음력 연도 선택 범위
    private var lunarYearRange: [Int] {
        let current = Calendar.current.component(.year, from: Date())
        return Array((current - 100)...(current + 30))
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
                        .padding(.top, 12)
                        .padding(.bottom, 18)

                    line("누구의 날") {
                        TextField("", text: $relation,
                                  prompt: Text("엄마, 친구…").foregroundColor(Night.starlight))
                            .multilineTextAlignment(.trailing)
                            .font(.body.weight(.semibold))
                            .accessibilityLabel("누구의 날")
                    }
                    line("세는 방식") {
                        Picker("세는 방식", selection: $style) {
                            ForEach(DDayCountStyle.allCases) { s in
                                Text(s.title).tag(s)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(.white)
                    }
                    line("매년 돌아오는 날") {
                        Toggle("매년 돌아오는 날", isOn: $repeatsYearly)
                            .labelsHidden()
                    }
                    line("위젯에 고정") {
                        Toggle("위젯에 고정", isOn: $pinToWidget)
                            .labelsHidden()
                    }
                    Rectangle().fill(Night.hairline).frame(height: 1)

                    if isEditing {
                        Button {
                            if let item { store.delete(item) }
                            dismiss()
                        } label: {
                            Text("이 날 지우기")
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
                    Button("취소") { dismiss() }
                        .tint(Night.starlight)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") { save() }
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
                      prompt: Text("이름 (예: 엄마 생신)").foregroundColor(Night.starlight))
                .font(.title2.bold())
                .accessibilityLabel("이름")
            Rectangle().fill(.white).frame(height: 2)
        }
    }

    // MARK: - 음력 · 양력

    private var calendarSwitch: some View {
        HStack(spacing: 0) {
            calendarOption("음력", lunar: true)
            calendarOption("양력", lunar: false)
        }
        .overlay(Rectangle().strokeBorder(.white, lineWidth: 1))
    }

    private func calendarOption(_ label: String, lunar: Bool) -> some View {
        let on = isLunar == lunar
        return Button {
            guard isLunar != lunar else { return }
            isLunar = lunar
            if lunar { syncLunarStateFromDate() }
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
            MoonView(lunarDay: isLunar ? lunarDay : nil, size: 60)
            VStack(alignment: .leading, spacing: 3) {
                Text(faceDateText)
                    .font(.title3.bold())
                ForEach(Array(comingLines(preview).enumerated()), id: \.offset) { i, text in
                    Text(text)
                        .font(.subheadline.weight(i == 0 ? .bold : .regular))
                        .foregroundStyle(i == 0 ? Night.moon : Night.starlight)
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 0) {
                Text(count.number)
                    .font(.title.weight(.black))
                    .monospacedDigit()
                    .foregroundStyle(Night.coral)
                Text(count.unit)
                    .font(.caption.weight(.semibold))
            }
            .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    /// 달 옆의 큰 날짜 (예: "11월 3일", 윤달이면 "윤4월 3일")
    private var faceDateText: String {
        if isLunar { return "\(lunarIsLeap ? "윤" : "")\(lunarMonth)월 \(lunarDay)일" }
        let c = Calendar.current.dateComponents([.month, .day], from: date)
        return "\(c.month ?? 1)월 \(c.day ?? 1)일"
    }

    /// 다가오는 날 두 번 (예: ["올해는 12월 11일 금요일 · 65번째", "내년은 11월 30일 화요일"])
    private func comingLines(_ preview: DDayItem) -> [String] {
        let cal = Calendar.current
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        guard repeatsYearly else {
            f.dateFormat = "yyyy년 M월 d일 EEEE"
            var lines = [f.string(from: date)]
            if preview.dayDifference() < 0 {
                lines.append("지난 날짜예요. 매년 돌아오는 날이면 아래에서 켜 주세요.")
            }
            return lines
        }
        f.dateFormat = "M월 d일 EEEE"
        let thisYear = cal.component(.year, from: Date())
        func label(_ d: Date) -> String {
            switch cal.component(.year, from: d) - thisYear {
            case 0: return "올해는"
            case 1: return "내년은"
            default: return "\(cal.component(.year, from: d))년은"
            }
        }
        let next = preview.effectiveDate()
        var first = "\(label(next)) \(f.string(from: next))"
        if let n = preview.nextAnniversaryCount() { first += " · \(n)번째" }
        guard let dayAfter = cal.date(byAdding: .day, value: 1, to: next) else { return [first] }
        let following = preview.effectiveDate(reference: dayAfter)
        return [first, "\(label(following)) \(f.string(from: following))"]
    }

    // MARK: - 날짜 고르기

    @ViewBuilder
    private var datePickers: some View {
        if isLunar {
            HStack(spacing: 0) {
                Picker("음력 연도", selection: $lunarYear) {
                    ForEach(lunarYearRange, id: \.self) { y in
                        Text("\(String(y))년").tag(y)
                    }
                }
                .onChange(of: lunarYear) { _, _ in recomputeDateFromLunar() }

                Picker("음력 월", selection: $lunarMonth) {
                    ForEach(1...12, id: \.self) { m in
                        Text("\(m)월").tag(m)
                    }
                }
                .onChange(of: lunarMonth) { _, _ in
                    // 월이 바뀌면 윤달 존재 여부를 다시 확인
                    if lunarIsLeap && !KoreanLunar.leapMonthExists(month: lunarMonth, gregorianYear: lunarYear) {
                        lunarIsLeap = false
                    }
                    recomputeDateFromLunar()
                }

                Picker("음력 일", selection: $lunarDay) {
                    ForEach(1...30, id: \.self) { d in
                        Text("\(d)일").tag(d)
                    }
                }
                .onChange(of: lunarDay) { _, _ in recomputeDateFromLunar() }

                Spacer(minLength: 0)

                if KoreanLunar.leapMonthExists(month: lunarMonth, gregorianYear: lunarYear) {
                    Toggle("윤달", isOn: $lunarIsLeap)
                        .fixedSize()
                        .font(.subheadline)
                        .onChange(of: lunarIsLeap) { _, _ in recomputeDateFromLunar() }
                }
            }
            .pickerStyle(.menu)
            .tint(.white)
            .padding(.leading, -12)
        } else {
            DatePicker("날짜", selection: $date, displayedComponents: .date)
                .environment(\.locale, Locale(identifier: "ko_KR"))
                .labelsHidden()
        }
    }

    /// 가는 줄로 나눈 한 줄: 왼쪽은 무엇인지, 오른쪽은 값
    private func line<Value: View>(_ label: String, @ViewBuilder value: () -> Value) -> some View {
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

    /// 음력 선택값 → 양력 date 로 변환하여 저장
    private func recomputeDateFromLunar() {
        if let d = KoreanLunar.occurrence(month: lunarMonth, day: lunarDay,
                                          isLeap: lunarIsLeap, inGregorianYear: lunarYear) {
            date = d
        }
    }

    /// 현재 date(양력) → 음력 선택 상태로 동기화 (양력→음력 전환 시)
    private func syncLunarStateFromDate() {
        let lunar = KoreanLunar.components(from: date)
        lunarYear = Calendar.current.component(.year, from: date)
        lunarMonth = lunar.month == 0 ? 1 : lunar.month
        lunarDay = lunar.day == 0 ? 1 : lunar.day
        lunarIsLeap = lunar.isLeap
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
                                   relation: trimmedRelation)
            store.add(newItem)
            if pinToWidget { store.pinnedID = newItem.id }
        }
        dismiss()
    }
}

#Preview {
    DDayEditorView(item: nil).environmentObject(DDayStore.shared)
}
