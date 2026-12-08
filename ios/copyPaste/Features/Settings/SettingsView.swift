import SwiftUI
import ComposableArchitecture
import GoogleMobileAds

struct SettingsView: View {
    let store: StoreOf<ClipboardHistoryFeature>
    @State private var keyboardUsageEnabled = KeyboardUsageCounter.shared.isEnabled
    @State private var showOnboarding = false
    @State private var showBackTapGuide = false
    @State private var showTrash = false
    @State private var showExportPicker = false
    @State private var exportURL: URL?
    /// 共有シートを閉じたあとに削除する対象（issue #80）
    @State private var sharedExportURL: URL?
    @State private var showExportFailure = false
    @State private var syncMode: CloudKitSyncMode = CloudKitSyncMode.current
    @State private var lastSyncedAt: Date? = CloudKitSyncStatus.lastSyncedAt

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: ClipKitSpacing.sectionGap) {
                    // Pro ヒーローカード（ダークサーフェス）。課金済みには出さない（issue #116）
                    if !store.isProUser {
                        Button {
                            store.send(.showPaywall(.settingsHero))
                        } label: {
                            DarkHeroCard {
                                HStack(spacing: 14) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: ClipKitRadius.badge + 1, style: .continuous)
                                            .fill(ClipKitColor.brandGradient)
                                            .frame(width: 46, height: 46)
                                        Image(systemName: "crown.fill")
                                            .font(.system(size: 22))
                                            .foregroundColor(ClipKitColor.crown)
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("ClipKit Pro")
                                            .font(.system(size: 17, weight: .heavy))
                                            .foregroundColor(ClipKitColor.textOnDark)
                                        Text("settings.proDescription")
                                            .font(.system(size: 12))
                                            .foregroundColor(ClipKitColor.textOnDarkSecondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundColor(ClipKitColor.textOnDarkSecondary)
                                }
                                .padding(18)
                            }
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, ClipKitSpacing.screenPadding)
                    }

                    // 使い方セクション（オンボーディング再表示）
                    CardGroup {
                        settingsRow(icon: "book.fill", iconColor: ClipKitColor.indigo, title: "settings.howToUse") {
                            showOnboarding = true
                        }
                        if UIDevice.current.userInterfaceIdiom == .phone {
                            CardDivider(leadingInset: 56)
                            settingsRow(
                                icon: "hand.tap",
                                iconColor: ClipKitColor.indigo,
                                title: "Set Up Back Tap",
                                tableName: "BackTapGuide"
                            ) {
                                showBackTapGuide = true
                            }
                            .accessibilityIdentifier("settings.backTapGuide")
                        }
                        CardDivider(leadingInset: 56)
                        settingsRow(icon: "star.fill", iconColor: ClipKitColor.favorite, title: "settings.writeReview") {
                            // 明示的に「書きに来た」最高意欲のユーザーには、Appleが表示を
                            // 握り潰しうるシステムダイアログではなく投稿画面を直接開く
                            AppReview.openWriteReviewPage()
                        }
                        CardDivider(leadingInset: 56)
                        settingsRow(icon: "envelope.fill", iconColor: Color(hex: 0x7B5BD6), title: "settings.contact") {
                            store.send(.satisfactionResponseNegative)
                        }
                        CardDivider(leadingInset: 56)
                        // Pro限定の機能も無料ユーザーに存在が見えるよう、王冠付きで出してペイウォールへ（issue #116）
                        settingsRow(icon: "trash.fill", iconColor: ClipKitColor.textSecondary, title: "settings.trash", isLocked: !store.isProUser) {
                            if store.isProUser {
                                showTrash = true
                            } else {
                                store.send(.showPaywall(.settingsTrash))
                            }
                        }
                    }
                    .padding(.horizontal, ClipKitSpacing.screenPadding)

                    // エクスポート・iCloud同期セクション（Pro限定。無料はロック表示）
                    if !store.isProUser {
                        CardGroup {
                            settingsRow(icon: "square.and.arrow.up", iconColor: ClipKitColor.textSecondary, title: "export.action", isLocked: true) {
                                store.send(.showPaywall(.settingsExport))
                            }
                            CardDivider(leadingInset: 56)
                            // 無料でも20件までは同期されているので「同期」そのものではなく「全件同期」をPro機能として見せる
                            settingsRow(icon: "icloud.fill", iconColor: Color(hex: 0x3AA3FF), title: "settings.iCloudSyncAll", isLocked: true) {
                                store.send(.showPaywall(.settingsICloud))
                            }
                        }
                        .padding(.horizontal, ClipKitSpacing.screenPadding)
                    } else {
                        CardGroup {
                            settingsRow(icon: "square.and.arrow.up", iconColor: ClipKitColor.textSecondary, title: "export.action") {
                                showExportPicker = true
                            }
                            CardDivider(leadingInset: 56)
                            HStack {
                                IconBadge(systemImage: "icloud.fill", colors: ClipKitColor.BadgeColors(background: Color(hex: 0x3AA3FF), foreground: .white), size: 29)
                                Text("settings.iCloudSync")
                                    .font(ClipKitFont.rowTitle)
                                    .foregroundColor(ClipKitColor.textPrimary)
                                    .padding(.leading, 12)
                                Spacer()
                                Picker("settings.iCloudSyncPicker", selection: $syncMode) {
                                    ForEach(CloudKitSyncMode.allCases, id: \.self) { mode in
                                        Text(mode.displayName).tag(mode)
                                    }
                                }
                                .tint(ClipKitColor.textTertiary)
                                .onChange(of: syncMode) { _, newMode in
                                    CloudKitSyncMode.current = newMode
                                }
                            }
                            .padding(.horizontal, ClipKitSpacing.cardPadding)
                            .padding(.vertical, ClipKitSpacing.rowVerticalPadding)
                        }
                        .padding(.horizontal, ClipKitSpacing.screenPadding)

                        VStack(alignment: .leading, spacing: 2) {
                            // 同期が動いているかどうかをユーザーが確認できるようにする（issue #103）
                            if syncMode.isEnabled {
                                Text(lastSyncedDescription)
                                    .font(.caption2)
                                    .foregroundColor(ClipKitColor.textTertiary)
                            }
                            Text("settings.iCloudSyncFooter")
                                .font(.caption2)
                                .foregroundColor(ClipKitColor.textTertiary)
                        }
                        .padding(.horizontal, ClipKitSpacing.screenPadding + ClipKitSpacing.cardPadding)
                    }

                    // Optional keyboard diagnostics are separate from ads / ATT consent.
                    VStack(alignment: .leading, spacing: 8) {
                        CardGroup {
                            Toggle(isOn: Binding(
                                get: { keyboardUsageEnabled },
                                set: { enabled in
                                    _ = KeyboardUsageCounter.shared.setEnabled(enabled)
                                    keyboardUsageEnabled = KeyboardUsageCounter.shared.isEnabled
                                }
                            )) {
                                Text(NSLocalizedString("measurement.features.title", tableName: "FeatureMeasurement", value: "Share category and keyboard operation counts", comment: "Optional diagnostics"))
                            }
                            .accessibilityIdentifier("settings.keyboardMeasurement")
                            .padding(ClipKitSpacing.cardPadding)
                        }
                        Text(NSLocalizedString("measurement.features.detail", tableName: "FeatureMeasurement", value: "Optional and off by default. Share fixed operation types and count ranges for category editing, classification, related suggestions, URL insertion requests, image copies, failures and snippet insertion requests through Firebase Analytics. No input, URLs, images, category names, tags, keywords, item IDs or destination apps are sent. Keyboard events require Full Access and wait in a limited queue until ClipKit opens. Host image pastes cannot be measured. Turning this off deletes unsent diagnostics. Firebase attaches its usual app/device information. Please opt in again because the scope has expanded.", comment: "Explains opt-in and content-free delayed diagnostics"))
                            .font(.caption)
                            .foregroundColor(ClipKitColor.textSecondary)
                    }
                    .padding(.horizontal, ClipKitSpacing.screenPadding)
                    Link(NSLocalizedString("paywall.privacyPolicy", value: "Privacy policy", comment: ""),
                         destination: URL(string: "https://clipkit-entaku.web.app/privacy-policy.html")!)
                        .font(.caption)
                        .padding(.horizontal, ClipKitSpacing.screenPadding)

                    // アプリ情報セクション
                    VStack(alignment: .leading, spacing: 8) {
                        SectionCaptionLabel(title: String(localized: "settings.appInfo"))
                        CardGroup {
                            HStack {
                                Text("settings.version")
                                    .font(ClipKitFont.rowTitle)
                                    .foregroundColor(ClipKitColor.textPrimary)
                                Spacer()
                                Text(appVersion)
                                    .font(ClipKitFont.meta)
                                    .foregroundColor(ClipKitColor.textTertiary)
                            }
                            .padding(.horizontal, ClipKitSpacing.cardPadding)
                            .padding(.vertical, ClipKitSpacing.rowVerticalPadding)
                        }
                    }
                    .padding(.horizontal, ClipKitSpacing.screenPadding)

                    // デバッグセクション（DEBUGビルドのみ）
                    #if DEBUG
                    VStack(alignment: .leading, spacing: 8) {
                        SectionCaptionLabel(title: String(localized: "settings.debug"))
                        CardGroup {
                            NavigationLink(destination: ScreenshotPreviewView()) {
                                HStack {
                                    IconBadge(systemImage: "camera.fill", colors: ClipKitColor.BadgeColors(background: ClipKitColor.badgeBlue.foreground, foreground: .white), size: 29)
                                    Text("settings.screenshotPreview")
                                        .font(ClipKitFont.rowTitle)
                                        .foregroundColor(ClipKitColor.textPrimary)
                                        .padding(.leading, 12)
                                    Spacer()
                                }
                                .padding(.horizontal, ClipKitSpacing.cardPadding)
                                .padding(.vertical, ClipKitSpacing.rowVerticalPadding)
                            }
                            CardDivider(leadingInset: 56)
                            NavigationLink(destination: KeyboardLogView()) {
                                HStack {
                                    IconBadge(systemImage: "keyboard", colors: ClipKitColor.BadgeColors(background: ClipKitColor.badgePurple.foreground, foreground: .white), size: 29)
                                    Text("settings.keyboardLog")
                                        .font(ClipKitFont.rowTitle)
                                        .foregroundColor(ClipKitColor.textPrimary)
                                        .padding(.leading, 12)
                                    Spacer()
                                }
                                .padding(.horizontal, ClipKitSpacing.cardPadding)
                                .padding(.vertical, ClipKitSpacing.rowVerticalPadding)
                            }
                        }
                        Text("settings.keyboardLogFooter")
                            .font(.caption)
                            .foregroundColor(ClipKitColor.textTertiary)
                            .padding(.horizontal, ClipKitSpacing.cardPadding)
                    }
                    .padding(.horizontal, ClipKitSpacing.screenPadding)
                    #endif
                }
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .background(ClipKitColor.canvas)
            .safeAreaInset(edge: .bottom) {
                if !store.isProUser {
                    BannerAdView()
                        .frame(height: BannerAdView.adaptiveHeight)
                }
            }
            .navigationTitle("settings.title")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showOnboarding) {
                OnboardingView {
                    showOnboarding = false
                }
            }
            .sheet(isPresented: $showBackTapGuide) {
                BackTapGuideView()
            }
            .sheet(isPresented: $showTrash) {
                TrashView(store: store)
            }
            .sheet(item: $exportURL, onDismiss: {
                // 共有が終わった一時ファイルを残置しない（issue #80）
                if let url = sharedExportURL {
                    ExportManager.cleanUp(url)
                    sharedExportURL = nil
                }
            }) { url in
                ShareSheet(url: url)
            }
            .alert("export.failed", isPresented: $showExportFailure) {
                Button("button.ok", role: .cancel) {}
            }
            .confirmationDialog("export.formatPicker", isPresented: $showExportPicker, titleVisibility: .visible) {
                Button("CSV") {
                    export(format: .csv)
                }
                Button("Markdown") {
                    export(format: .markdown)
                }
                Button("button.cancel", role: .cancel) {}
            }
            .onAppear {
                // 設定画面を開くたびに最新の同期時刻を読み直す
                lastSyncedAt = CloudKitSyncStatus.lastSyncedAt
            }
        }
    }

    // MARK: - Export

    /// エクスポートをメインスレッドから外して実行する（issue #79）。
    ///
    /// 以前はボタンのアクションから直接同期的に呼んでいたため、履歴件数が多いと
    /// 文字列構築とファイルI/OでUIが固まる作りだった。
    /// 書き込み失敗時はnilが返るので、その場合はエラーを出す（issue #72）。
    private func export(format: ExportFormat) {
        let items = store.items
        Task {
            let url = await Task.detached(priority: .userInitiated) {
                ExportManager.export(items, format: format)
            }.value

            await MainActor.run {
                if let url {
                    sharedExportURL = url
                    exportURL = url
                } else {
                    showExportFailure = true
                }
            }
        }
    }

    // MARK: - Computed Properties

    /// 「最終同期: 5分前」または「まだ同期していません」を返す（issue #103）
    private var lastSyncedDescription: String {
        guard let lastSyncedAt else {
            return String(localized: "settings.iCloudSyncNeverSynced")
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        let relative = formatter.localizedString(for: lastSyncedAt, relativeTo: Date())
        return String(format: String(localized: "settings.iCloudSyncLastSynced"), relative)
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"
    }

    // MARK: - Row Builder

    @ViewBuilder
    private func settingsRow(
        icon: String,
        iconColor: Color,
        title: LocalizedStringKey,
        tableName: String? = nil,
        isLocked: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                IconBadge(systemImage: icon, colors: ClipKitColor.BadgeColors(background: iconColor, foreground: .white), size: 29)
                Text(title, tableName: tableName)
                    .font(ClipKitFont.rowTitle)
                    .foregroundColor(ClipKitColor.textPrimary)
                    .padding(.leading, 12)
                Spacer()
                if isLocked {
                    // Pro限定（タップでペイウォール）
                    Image(systemName: "crown.fill")
                        .font(.system(size: 13))
                        .foregroundColor(ClipKitColor.crown)
                        .accessibilityLabel(Text("settings.proOnly"))
                }
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(ClipKitColor.textTertiary)
            }
            .padding(.horizontal, ClipKitSpacing.cardPadding)
            .padding(.vertical, ClipKitSpacing.rowVerticalPadding)
        }
        .buttonStyle(.plain)
    }

}

#Preview {
    SettingsView(store: Store(initialState: ClipboardHistoryFeature.State()) {
        ClipboardHistoryFeature()
    })
}
