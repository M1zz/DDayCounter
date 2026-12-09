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

    /// 무료 앱. 파는 것이 없다.
    static let monetization = LeeoMonetization.free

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
            .minimalPermissions    // 권한을 묻지 않는다
        ],
        notApplicable: [
            .accountDeletion: "계정이 없다. 로그인도 회원가입도 없다."
        ]
    )
}
