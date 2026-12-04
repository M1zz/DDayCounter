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
        _pinToWidget = State(initialValue: false)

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
            Form {
                Section {
                    TextField("제목 (예: 수능, 우리 기념일)", text: $title)
                    Picker("달력", selection: $isLunar) {
                        Text("양력").tag(false)
                        Text("음력").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: isLunar) { _, nowLunar in
                        if nowLunar { syncLunarStateFromDate() }
                    }

                    if isLunar {
                        lunarDatePickers
                    } else {
                        DatePicker("날짜", selection: $date, displayedComponents: .date)
                            .environment(\.locale, Locale(identifier: "ko_KR"))
                    }

                    Toggle("매년 반복 (생일·기념일)", isOn: $repeatsYearly)

                    nextOccurrenceRow
                } header: {
                    Text("정보")
                } footer: {
                    if isLunar {
                        Text("음력 날짜로 저장돼요.\n매년 반복을 켜면 매해 같은 음력 날짜에 맞춰\n자동으로 계산돼요. (양력 날짜는 매년 달라져요)")
                            .fixedSize(horizontal: false, vertical: true)
                            .lineSpacing(3)
                    }
                }

                relationSection

                Section("카운트 방식") {
                    Picker("방식", selection: $style) {
                        ForEach(DDayCountStyle.allCases) { s in
                            Text(s.title).tag(s)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text(previewText)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: colorHex) ?? .accentColor)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 4)
                }

                Section("아이콘") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(DDayPalette.symbols, id: \.self) { s in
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
                                    .onTapGesture { symbol = s }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("색상") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(DDayPalette.colors, id: \.self) { hex in
                                Circle()
                                    .fill(Color(hex: hex) ?? .accentColor)
                                    .frame(width: 34, height: 34)
                                    .overlay(
                                        Circle().stroke(.primary, lineWidth: colorHex == hex ? 3 : 0)
                                            .padding(2)
                                    )
                                    .onTapGesture { colorHex = hex }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section {
                    Toggle("위젯에 이 디데이 고정", isOn: $pinToWidget)
                } footer: {
                    Text("켜면 홈·잠금 화면 위젯의 기본 표시가 이 디데이로 설정됩니다.")
                }

                if isEditing {
                    Section {
                        Button(role: .destructive) {
                            if let item { store.delete(item) }
                            dismiss()
                        } label: {
                            Label("삭제", systemImage: "trash")
                                .frame(maxWidth: .infinity, alignment: .center)
                        }
                    }
                }
            }
            .navigationTitle(isEditing ? "디데이 편집" : "디데이 추가")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") { save() }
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
        if repeatsYearly {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(nextOccurrenceLabel)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(preview.countText())
                        .font(.headline)
                        .foregroundStyle(Color(hex: colorHex) ?? .accentColor)
                }
                Text(preview.solarDateText())
                    .font(.body.weight(.semibold))
                if let detail = nextOccurrenceDetail(preview) {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 2)
            .accessibilityElement(children: .combine)
        } else if preview.dayDifference() < 0 {
            Text("지난 날짜예요. 생일이라면 매년 반복을 켜면 다음 생일을 알려드려요.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var nextOccurrenceLabel: String {
        let t = title
        return (t.contains("생일") || t.contains("생신")) ? "다음 생일" : "다음 돌아오는 날"
    }

    /// 예: "음력 3월 5일 · 67번째"
    private func nextOccurrenceDetail(_ preview: DDayItem) -> String? {
        var parts: [String] = []
        if let lunar = preview.lunarText() { parts.append(lunar) }
        if let n = preview.nextAnniversaryCount() { parts.append("\(n)번째") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    // MARK: - 관계 선택 UI

    private var relationSection: some View {
        Section {
            TextField("직접 입력 (예: 엄마, 친구)", text: $relation)
            ForEach(DDayRelation.groups) { group in
                VStack(alignment: .leading, spacing: 6) {
                    Text(group.title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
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
            Text("관계")
        } footer: {
            Text("누구와 관련된 날인지 적어두면 목록과 위젯에 함께 표시돼요. 비워두면 표시하지 않아요.")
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
                .foregroundStyle(selected ? tint : .primary)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - 음력 날짜 선택 UI

    @ViewBuilder
    private var lunarDatePickers: some View {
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

        if KoreanLunar.leapMonthExists(month: lunarMonth, gregorianYear: lunarYear) {
            Toggle("윤달", isOn: $lunarIsLeap)
                .onChange(of: lunarIsLeap) { _, _ in recomputeDateFromLunar() }
        }

        HStack {
            Text("양력")
                .foregroundStyle(.secondary)
            Spacer()
            Text(solarDateString)
                .foregroundStyle(Color(hex: colorHex) ?? .accentColor)
        }
        .font(.subheadline)
    }

    private var solarDateString: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = "yyyy년 M월 d일 (E)"
        return f.string(from: date)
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
            updated.repeatsYearly = repeatsYearly
            updated.isLunar = isLunar
            updated.relation = trimmedRelation
            store.update(updated)
            if pinToWidget { store.pinnedID = updated.id }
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
    LegacyDDayEditorView(item: nil).environmentObject(DDayStore.shared)
}

/// 디데이에 붙일 수 있는 관계 프리셋 (직접 입력도 가능)
enum DDayRelation {
    struct Group: Identifiable {
        let title: String
        let relations: [String]
        var id: String { title }
    }

    static let groups: [Group] = [
        Group(title: "가족", relations: [
            "엄마", "아빠", "할머니", "할아버지", "외할머니", "외할아버지",
            "아내", "남편", "아들", "딸",
            "형", "오빠", "누나", "언니", "동생",
            "이모", "고모", "삼촌", "외삼촌",
            "시어머니", "시아버지", "장모님", "장인어른", "손주"
        ]),
        Group(title: "지인", relations: [
            "연인", "친구", "동료", "선배", "후배", "선생님", "반려동물"
        ])
    ]
}
