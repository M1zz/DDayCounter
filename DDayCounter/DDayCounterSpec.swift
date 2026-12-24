//
//  DDayCounterSpec.swift
//  DDayCounter
//
//  LeeoKit 계약 — 의견 · 리뷰 요청 · 사용 통계 · 크래시 진단 · 새 버전 안내가 여기서 켜진다.
//

import Foundation
import LeeoKit

/// 의견과 사용 통계는 다른 앱들과 같은 허브 컨테이너(public DB)로 가고, `appIdentifier` 로 나뉜다.
enum DDayCounterSpec: LeeoAppSpec {
    /// 허브에서 이 앱을 묶는 식별 이름. 바꾸면 지난 기록과 갈라진다.
    static let appName = "음력 계산기"
    static let developerEmail = "leeo@kakao.com"
    static let appStoreID: String? = "6819750108"

    static let feedback = LeeoFeedbackConfig(
        containerIdentifier: "iCloud.com.Ysoup.FeedbackHub",
        appIdentifier: "com.leeo.DDayCounter"
    )

    /// 앱이 한국어로 떠 있으면 한국어 페이지, 아니면 영어 페이지(docs/en/, 스토어 en-US 와 같은 주소).
    private static let pages = Bundle.main.preferredLocalizations.first == "ko"
        ? "https://m1zz.github.io/DDayCounter/"
        : "https://m1zz.github.io/DDayCounter/en/"

    static let legal = LeeoLegalConfig(
        privacyURL: URL(string: pages + "privacy.html")!,
        supportURL: URL(string: pages + "support.html")!,
        createsAccounts: false
    )

    /// 무료 앱. 기능은 팔지 않고 응원(팁)만 받는다.
    static let monetization = LeeoMonetization.free

    /// 개발자 응원(팁). 소모성 세 가지, 작은 것부터. 기능을 열지 않는다 — 무료 앱이라 혼자 돈다(`startStandalone`).
    @MainActor static let tipJar = LeeoTipJar(config: LeeoTipJarConfig(productIDs: [
        "com.leeo.DDayCounter.tip.small", "com.leeo.DDayCounter.tip.medium", "com.leeo.DDayCounter.tip.large",
    ]))

    /// 디데이 목록은 위젯과 앱 그룹으로 나눠 쓴다 — 백업 금고가 그것도 함께 뜬다.
    static let appGroups = ["group.com.leeo.DDayCounter"]

    /// 기본(no-op)에서 실제 싱크로 바꾸는 것이 사용 통계를 켠다.
    static let analytics: any LeeoAnalytics = LeeoUsageAnalytics(spec: DDayCounterSpec.self)

    static let capabilities = LeeoCapabilities(
        implemented: [
            .crashReporting,       // LeeoDiagnostics (MetricKit)
            .analytics,
            .feedbackChannel,
            .policyLinks,
            .supportPage,
            .widgets,
            .minimalPermissions    // 알림 · 캘린더 쓰기만, 그 기능을 켤 때 묻는다
        ],
        notApplicable: [
            .accountDeletion: "계정이 없다. 로그인도 회원가입도 없다."
        ]
    )
}

// MARK: - 앞으로 만들 것
//
// 설정 ▸ 앞으로 만들 기능(`LeeoRoadmapView`)이 이 목록을 그대로 보여 준다.
// 개발하다 "이건 다음에" 가 생기면 여기에 한 줄을 더한다. 새 항목은 `.planned`, 손대기 시작하면 `.building`,
// 내보내면 `.shipped("버전")`. id 는 한 번 정하면 바꾸지 않는다. 문구는 사용자 말로, 앱의 모든 언어로 채운다.
extension DDayCounterSpec {
    static var roadmap: [LeeoRoadmapItem] {[
        .init(id: "notify.before", status: .shipped("2026.52.1"),
              title: String(localized: "Reminders before the day", comment: "Roadmap item: notify.before"),
              detail: String(localized: "Get a notification a week ahead and on the day, so nothing sneaks up on you.", comment: "Roadmap item detail: notify.before")),
        .init(id: "notify.each", status: .shipped("2026.52.1"),
              title: String(localized: "Reminders for each date", comment: "Roadmap item: notify.each"),
              detail: String(localized: "Turn reminders on or off for each date and choose how many days ahead.", comment: "Roadmap item detail: notify.each")),
        .init(id: "calendar.export", status: .shipped("2026.52.1"),
              title: String(localized: "Add to Calendar", comment: "Roadmap item: calendar.export"),
              detail: String(localized: "Put the next 10 years of dates straight into your calendar.", comment: "Roadmap item detail: calendar.export")),
        .init(id: "share.family", status: .shipped("2026.52.1"),
              title: String(localized: "Send a lunar birthday to family by link", comment: "Roadmap item: share.family"),
              detail: String(localized: "Family can open the link and see the days left, even without the app.", comment: "Roadmap item detail: share.family")),
    ]}
}
