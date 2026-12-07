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
            .accessibilityLabel("\(step.rawValue + 1)단계 / 3단계")

            Spacer()

            if step != .widget {
                Button("건너뛰기") { finish() }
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
                Text("음력 계산기")
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)
                    .accessibilityAddTraits(.isHeader)
                Text("어떤 달력을 기본으로 사용할까요?")
                    .font(.headline)
                    .foregroundStyle(Night.moon)
                Text("디데이를 추가할 때 기본으로 적용됩니다.\n각 디데이마다 나중에 바꿀 수 있어요.")
                    .font(.subheadline)
                    .foregroundStyle(Night.starlight)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 24)

            VStack(spacing: 12) {
                Button { choose(.solar) } label: {
                    modeLabel(title: "양력", subtitle: "일반 달력 (그레고리력)", filled: false)
                }
                .buttonStyle(.plain)

                Button { choose(.lunar) } label: {
                    modeLabel(title: "음력", subtitle: "설·추석·음력 생일 등", filled: true)
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// 흰 판에 밤하늘 글자(채움) 또는 흰 테두리에 흰 글자. 둘 다 밤하늘 위 19:1
    private func modeLabel(title: String, subtitle: String, filled: Bool) -> some View {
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
            ? [("엄마 생신", "🎂"), ("아빠 생신", "🎁"), ("할아버지 제사", "🕯️")]
            : [("생일", "🎂"), ("결혼기념일", "💍"), ("수능", "📚")]
    }

    /// 입력값으로 만든 디데이 — 앱의 실제 계산 코드로 D-day 와 양력 날짜를 낸다
    private var draft: DDayItem {
        let date: Date
        if isLunar {
            let year = Calendar.current.component(.year, from: Date())
            date = KoreanLunar.occurrence(month: lunarMonth, day: lunarDay, isLeap: false,
                                          inGregorianYear: year) ?? Date()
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
                Text(isLunar ? "첫 음력 날짜를 넣어 볼까요?" : "첫 디데이를 만들어 볼까요?")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text(isLunar ? "음력으로 넣으면 올해 양력 날짜를 바로 알려드려요."
                             : "날짜를 고르면 남은 날을 바로 세어 드려요.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 10) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(presets, id: \.title) { p in presetChip(p) }
                    }
                }
                TextField("제목", text: $title)
                    .textFieldStyle(.roundedBorder)
                    .submitLabel(.done)
            }

            if isLunar {
                HStack(spacing: 0) {
                    Picker("음력 월", selection: $lunarMonth) {
                        ForEach(1...12, id: \.self) { Text("\($0)월").tag($0) }
                    }
                    Picker("음력 일", selection: $lunarDay) {
                        ForEach(1...30, id: \.self) { Text("\($0)일").tag($0) }
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 140)
                .clipped()
            } else {
                DatePicker("날짜", selection: $solarDate, displayedComponents: .date)
                    .environment(\.locale, Locale(identifier: "ko_KR"))
            }

            Toggle("매년 반복 (생일·기념일)", isOn: $repeatsYearly)

            resultCard(draft)

            Button {
                let item = draft
                store.add(item)
                savedItem = item
                go(.widget)
            } label: {
                Text("저장하고 계속")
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
                Text("홈 화면에 놓아 두세요")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text("앱을 열지 않아도 남은 날이 위젯에 보여요.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if let savedItem {
                widgetPreview(savedItem)
                    .frame(maxWidth: .infinity)
            }

            VStack(alignment: .leading, spacing: 14) {
                howToRow(1, "홈 화면의 빈 곳을 길게 누르세요.")
                howToRow(2, "왼쪽 위의 편집 → 위젯 추가를 누르세요.")
                howToRow(3, "'음력 계산기'를 찾아 원하는 크기로 놓으세요.")
            }

            Text("잠금 화면에도 놓을 수 있어요. 위젯에 보일 디데이는 목록에서 행을 밀어 바꿀 수 있어요.")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Button {
                finish()
            } label: {
                Text("시작하기")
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
        .accessibilityLabel("위젯 미리보기, \(item.title), \(item.countText())")
    }

    private func howToRow(_ n: Int, _ text: String) -> some View {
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
