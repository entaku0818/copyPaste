//
//  copyPasteApp.swift
//  copyPaste
//
//  Created by 遠藤拓弥 on 2025/05/02.
//

import SwiftUI
import ComposableArchitecture
import FirebaseCore
import FirebaseAnalytics

class AppDelegate: NSObject, UIApplicationDelegate {
  func application(_ application: UIApplication,
                   didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
    FirebaseApp.configure()
    ConversionAnalytics.shared.launch()
    Analytics.logEvent(AnalyticsEventAppOpen, parameters: nil)
    // 起動回数はここで数える。プロセス起動につき必ず1回しか呼ばれないため。
    // 以前はViewの .onAppear を起点にしていたが、TabViewが複数タブの onAppear を
    // 発火させるため1回の起動で2回数えられ、「初回は聞かない」はずのレビュー事前確認が
    // 初回起動で出ていた（issue #105）。
    AppReview.incrementLaunchCount()
    #if DEBUG
    // 広告のE2Eテストを毎回同じ状態から始められるようにする。
    // 表示回数・クールダウンはUserDefaultsに永続化しているため、
    // これが無いとアプリを入れ直さない限りテストが再現しない。
    if ProcessInfo.processInfo.arguments.contains("--reset-ad-state") {
      FullScreenAdCoordinator.shared.resetForTesting()
      AppOpenAdManager.shared.resetForTesting()
      InterstitialAdManager.shared.resetForTesting()
    }
    // コピー5回ぶんを仕込んで、タブ切替だけでインタースティシャルを出せる状態にする
    if ProcessInfo.processInfo.arguments.contains("--seed-interstitial-ready") {
      InterstitialAdManager.shared.seedPendingForTesting()
    }
    #endif
    return true
  }
}


@main
struct ClipKitApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    private let store = Store(
        initialState: ClipboardHistoryFeature.State()
    ) {
        ClipboardHistoryFeature()
    }

    init() {
        RevenueCatManager.shared.configure()
        AdManager.shared.configure()
    }

    private var mainView: some View {
        ContentView(store: store)
            // オンボーディング中やスクリーンショットモードでは出さないため、
            // 本編のViewにだけ紐づける
            .appOpenAdLifecycle()
    }

    var body: some Scene {
        WindowGroup {
            Group {
            #if DEBUG
            // Unit tests mutate shared defaults (including onboarding). Do not let the
            // host UI start a second live monitoring store alongside TestStore fixtures.
            if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
                Color.clear
            } else if ProcessInfo.processInfo.arguments.contains("--screenshots") {
                let args = ProcessInfo.processInfo.arguments
                let screenIndex = args.firstIndex(of: "--screen").flatMap { Int(args[$0 + 1]) } ?? 0
                let screens = ScreenshotScreen.allCases
                let screen = screens[min(screenIndex, screens.count - 1)]
                screenshotView(for: screen, language: .japanese)
            } else if hasCompletedOnboarding {
                mainView
                    .onOpenURL(perform: handleOpenURL)
            } else {
                OnboardingView {
                    // 本編に入った直後に1回だけトライアル案内を出す（issue #115）
                    AutoPaywallStorage.markOnboardingCompleted()
                    hasCompletedOnboarding = true
                }
            }
            #else
            if hasCompletedOnboarding {
                mainView
                    .onOpenURL(perform: handleOpenURL)
            } else {
                OnboardingView {
                    // 本編に入った直後に1回だけトライアル案内を出す（issue #115）
                    AutoPaywallStorage.markOnboardingCompleted()
                    hasCompletedOnboarding = true
                }
            }
            #endif
            }
            .tint(ClipKitColor.indigo)
            .task { flushKeyboardUsage() }
            .onChange(of: scenePhase, initial: true) { old, phase in
                if phase == .active {
                    ConversionAnalytics.shared.foreground()
                    if FeatureMeasurementAnalytics.live.collectionAllowed() {
                        KeyboardRetention(defaults: .standard, counter: .shared).observe(
                            now: Date(), setting: .read(UserDefaults.standard.stringArray(forKey: "AppleKeyboards"))
                        ) { name, params in
                            Analytics.logEvent(name, parameters: params)
                        }
                    }
                    if old != phase { flushKeyboardUsage() }
                } else if phase == .background {
                    ConversionAnalytics.shared.background()
                }
            }
        }
    }

    private func flushKeyboardUsage() {
        KeyboardUsageCounter.shared.flush { count in
            Analytics.logEvent("keyboard_snippet_insert_requested", parameters: ["count": count, "schema_version": 1])
        }
    }

    /// clipkit://subscription（キーボード拡張・ウィジェットから）→ ペイウォール。
    /// source クエリで入口を区別する（issue #116）
    private func handleOpenURL(_ url: URL) {
        if let source = PaywallSource.fromDeepLink(url) {
            store.send(.showPaywall(source))
        }
    }

    #if DEBUG
    @ViewBuilder
    private func screenshotView(for screen: ScreenshotScreen, language: AppLanguage) -> some View {
        AppStoreScreenshotView(
            caption: screen.caption(language: language),
            background: screen.screenshotBackground
        ) {
            screenshotContent(for: screen, language: language)
        }
    }
    #endif
}
