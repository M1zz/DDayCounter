//
//  DDayConfigurationIntent.swift
//  DDayWidget
//
//  위젯을 길게 눌러 "표시할 디데이"를 선택할 수 있게 하는 App Intent 설정
//

import AppIntents
import WidgetKit

// 디데이 항목(DDayEntity · DDayEntityQuery)은 앱과 함께 쓰므로 Shared/DDayEntity.swift 에 있다.

// 참고: 위젯에서 디데이를 고르지 않았을 때(dday == nil)는
// DDayProvider.resolveItem 이 "앱에서 고정한 디데이 → 첫 항목" 순으로 기본값을 채웁니다.

/// 위젯 구성 인텐트
struct SelectDDayIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Choose a Date"
    static var description = IntentDescription("Choose the date to show in the widget.")

    @Parameter(title: "Countdown")
    var dday: DDayEntity?

    init() {}

    init(dday: DDayEntity?) {
        self.dday = dday
    }
}
