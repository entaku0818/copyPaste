import SwiftUI
import ComposableArchitecture

public struct ContentView: View {
    let store: StoreOf<ClipboardHistoryFeature>
    @State private var selectedTab = 1
#if DEBUG && targetEnvironment(simulator)
    @State private var showKeyboardConnectionVerification = KeyboardConnectionVerificationView.isEnabled
#endif
    @StateObject private var pipManager = PiPManager.shared
    @StateObject private var pipLaunchRequest = PiPLaunchRequest.shared

    public var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                MonitoringView(store: store)
            }
            .tabItem {
                Label("tab.monitoring", systemImage: "play.circle.fill")
            }
            .tag(0)

            NavigationStack {
                ClipboardHistoryView(store: store)
            }
            .tabItem {
                Label("tab.history", systemImage: "clock.fill")
            }
            .tag(1)

            NavigationStack {
                FavoritesView(store: store)
            }
            .tabItem {
                Label("tab.favorites", systemImage: "star.fill")
            }
            .tag(2)

            NavigationStack {
                SnippetsView(store: store)
            }
            .tabItem {
                Label("snippets.title", systemImage: "text.quote")
            }
            .tag(3)

            NavigationStack {
                SettingsView(store: store)
            }
            .tabItem {
                Label("tab.settings", systemImage: "gearshape.fill")
            }
            .tag(4)
        }
        .background {
            PiPSourceView { sourceView in
                pipManager.onPiPStateChange = { store.send(.pipStateChanged($0)) }
                pipManager.updateItems(store.items)
                pipManager.setup(sourceView: sourceView)
            }
            .frame(width: 1, height: 1)
            .allowsHitTesting(false)
        }
        .onChange(of: pipLaunchRequest.isPending, initial: true) { _, pending in
            guard pending else { return }
            pipLaunchRequest.consume()
            selectedTab = 0
            store.send(.startMonitoring)
            pipManager.startPiP()
        }
        .onReceive(SaveToClipKitIntent.savedItems) { result in
            store.send(.sharedItemSaved(result.item, removedIDs: result.removedIDs))
        }
        .alert("pip.startFailure", isPresented: $pipManager.showStartError) {
            Button("button.ok", role: .cancel) {}
        } message: {
            Text("pip.startFailureHelp")
        }
#if DEBUG && targetEnvironment(simulator)
        .fullScreenCover(isPresented: $showKeyboardConnectionVerification) {
            KeyboardConnectionVerificationView()
                .interactiveDismissDisabled()
        }
#endif
        .task { FeatureMeasurementAnalytics.live.flush() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            FeatureMeasurementAnalytics.live.flush()
        }
        .tint(ClipKitColor.indigo)
        .onChange(of: selectedTab) { _, _ in
            store.send(.tabChanged)
        }
        // レビュー事前確認は画面中央のモーダルで出す。
        //
        // fullScreenCover は presentation style が .fullScreen のため、
        // presentationBackground(.clear) にしても背面が描画されず画面全体が
        // 黒くなる（UIKitが presenting view を外すため）。
        // .overFullScreen 相当をSwiftUIから指定できないので、
        // TabViewの親であるここにoverlayとして重ねてタブバーごと覆う。
        .overlay {
            if store.showSatisfactionPrompt {
                SatisfactionPromptView(
                    onSatisfied: { store.send(.satisfactionResponsePositive) },
                    onUnsatisfied: { store.send(.satisfactionResponseNegative) }
                )
                // 「表示した」記録は実際に画面に出たここで行う（判定時ではない）
                .onAppear { store.send(.satisfactionPromptShown) }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.showSatisfactionPrompt)
        // store 経由のペイウォールはどのタブを表示中でも出せるよう TabView の親に付ける。
        // 以前は履歴タブにしか付いておらず、設定タブ表示中にキーボードやウィジェットから
        // clipkit://subscription で開いても何も出なかった（issue #116）
        .sheet(
            isPresented: Binding(
                get: { store.showPaywall },
                set: { if !$0 { store.send(.dismissPaywall) } }
            )
        ) {
            PaywallView(source: store.paywallSource)
        }
        // 設定の「お問い合わせ」からも開くので同じ理由でここに置く
        .sheet(
            isPresented: Binding(
                get: { store.showFeedbackForm },
                set: { if !$0 { store.send(.dismissFeedbackForm) } }
            )
        ) {
            FeedbackFormView()
        }
    }
}

#Preview {
    ContentView(
        store: Store(
            initialState: ClipboardHistoryFeature.State()
        ) {
            ClipboardHistoryFeature()
        }
    )
} 
