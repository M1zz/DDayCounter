//
//  DDayCounterClipApp.swift
//  DDayCounterClip
//
//  가족이 보낸 링크를 누르면 앱 없이 열린다. 그 음력 생일이 올해 양력으로 언제인지, 며칠 남았는지 보고,
//  날짜도 바꿔 본다 (→ DDayCounter/Shared/ClipDay.swift). 받은 날은 담아 두었다가 앱을 받으면 목록에 들어가 알림이 잡힌다.
//

import StoreKit
import SwiftUI

/// 앱과 같은 앱 그룹 (앱은 DDayStore.swift 에 둔다. 앱 클립은 저장소를 싣지 않는다)
enum AppGroup {
    static let identifier = "group.com.leeo.DDayCounter"
}

@main
struct DDayCounterClipApp: App {
    @State private var day: ClipDay?

    var body: some Scene {
        WindowGroup {
            ClipView(day: day)
                .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { open($0.webpageURL) }
                .onOpenURL { open($0) }
                #if DEBUG
                // 시뮬레이터에서 링크를 흉내 낼 때(`_XCAppClipURL`) — simctl 로 띄우면 시스템이 넘겨 주지 않는다.
                .onAppear { open(ProcessInfo.processInfo.environment["_XCAppClipURL"].flatMap(URL.init(string:))) }
                #endif
                .preferredColorScheme(.dark)
        }
    }

    private func open(_ url: URL?) {
        guard let found = ClipDay(url: url) else { return }
        day = found
        found.keepForApp()
    }
}

struct ClipView: View {
    let day: ClipDay?
    @State private var showsStore = false
    @State private var solar = Date()

    var body: some View {
        List {
            if let item = day?.item() {
                Section { header(item) }
                    .listRowBackground(Color.clear)
            }
            Section {
                DatePicker("Solar Date", selection: $solar, displayedComponents: .date)
                    .environment(\.locale, AppLocale.locale)
                HStack {
                    Text("Lunar Date")
                    Spacer()
                    Text(KoreanLunar.lunarString(from: solar)).foregroundStyle(Night.moon)
                }
            } header: {
                Text("Convert a Date")
            }
            .listRowBackground(Color.white.opacity(0.08))
        }
        .scrollContentBackground(.hidden)
        .background(Night.sky.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            Button { showsStore = true } label: {
                Label("Get the App for Reminders", systemImage: "bell.fill")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(Night.moon)
            .foregroundStyle(Night.sky)
            .padding(20)
        }
        .appStoreOverlay(isPresented: $showsStore) { SKOverlay.AppClipConfiguration(position: .bottom) }
    }

    /// 이름 · 그날 뜨는 달 · 남은 날 · 올해 양력 날짜
    private func header(_ item: DDayItem) -> some View {
        let count = item.countParts()
        return VStack(spacing: 12) {
            MoonView(lunarDay: item.moonDay(), size: 72)
            Text(verbatim: item.title).font(.title2.bold())
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(verbatim: count.number).font(.system(size: 56, weight: .heavy, design: .rounded))
                Text(verbatim: count.unit).font(.title3.weight(.semibold))
            }
            .foregroundStyle(Night.coral)
            VStack(spacing: 4) {
                if let lunar = item.lunarText() { Text(verbatim: lunar).foregroundStyle(Night.moon) }
                Text(verbatim: item.solarDateText()).foregroundStyle(Night.starlight)
            }
            .font(.subheadline)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}
