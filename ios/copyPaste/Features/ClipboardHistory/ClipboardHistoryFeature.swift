import Foundation
import ComposableArchitecture
import UIKit
import OSLog
import StoreKit
import FirebaseAnalytics

@Reducer
struct ClipboardHistoryFeature {
    @ObservableState
    struct State: Equatable {
        var items: [ClipboardItem] = []
        let maxItems: Int = Int.max
        var isMonitoring: Bool = false
        /// Initial capture starts after persisted history loads, on any initial tab.
        var hasInitializedMonitoring: Bool = false
        var startMonitoringAfterInitialLoad: Bool = false
        // 起動前のコピーも初回の監視で取り込む。
        var lastChangeCount: Int = -1
        // No readable payload; this is a retry marker, not proof of permission denial.
        var clipboardReadFailed: Bool = false
        var isAppActive: Bool = true
        var isPiPActive: Bool = false
        var showPermissionAlert: Bool = false
        var hasRequestedPermission: Bool = UserDefaults.standard.bool(forKey: "hasRequestedClipboardPermission")
        var selectedImageItem: ClipboardItem?
        var searchText: String = ""
        var selectedCategory: ItemCategory? = nil
        var showPaywall: Bool = false
        /// storeのシートで出すペイウォールの入口。購入・閉じるの計測に載せる（issue #114）
        var paywallSource: PaywallSource = .historyBanner
        /// クリップボード許可アラートと重なるため自動の課金案内を見送った。閉じたら判定し直す（issue #115）
        var isAutoPaywallDeferred: Bool = false
        var isProUser: Bool = false
        var trashedItems: [ClipboardItem] = []
        var snippets: [Snippet] = []
        var copiedSnippetID: UUID?
        var copyCount: Int = UserDefaults.standard.integer(forKey: "clipkit.copyCount")
        var captureCount: Int = UserDefaults.standard.integer(forKey: "clipkit.captureCount")
        var showSatisfactionPrompt: Bool = false
        var showFeedbackForm: Bool = false
        /// 事前確認シートを出すきっかけになったトリガー（表示時のAnalytics記録に使う）
        var pendingReviewTrigger: AppReview.Trigger?
        /// 起動回数を二重にカウントしないためのフラグ（onAppearは複数回呼ばれうる）
        var hasCountedLaunch: Bool = false
        /// 今回の起動が通算何回目か（.onAppearでインクリメントされる）
        var launchCount: Int = 0

        // 履歴件数制限（無料: 20件、Pro: 無制限）
        static let freeHistoryLimit = 20
        var maxHistoryCount: Int {
            return isProUser ? Int.max : Self.freeHistoryLimit
        }

        // スニペット件数制限（無料: 3件、Pro: 無制限）
        static let freeFavoriteLimit = 10
        static let freeSnippetLimit = 3
        var maxSnippetCount: Int {
            return isProUser ? Int.max : Self.freeSnippetLimit
        }
        var canAddSnippet: Bool {
            snippets.count < maxSnippetCount
        }

        // 無料版で表示できる履歴の起点（3日前以降）
        var freeHistoryStartDate: Date {
            Calendar.current.date(byAdding: .day, value: -3, to: Date()) ?? Date()
        }

        // 検索結果のフィルタリング
        var filteredItems: [ClipboardItem] {
            // 無料版は直近3日のみ
            var baseItems = isProUser ? items : items.filter { $0.timestamp >= freeHistoryStartDate }

            // カテゴリフィルター
            if let cat = selectedCategory {
                baseItems = baseItems.filter { $0.category == cat }
            }

            if searchText.isEmpty {
                return baseItems
            }

            return baseItems.filter { item in
                let q = searchText
                switch item.type {
                case .text:
                    return item.textContent?.localizedCaseInsensitiveContains(q) ?? false
                case .url:
                    return item.url?.absoluteString.localizedCaseInsensitiveContains(q) ?? false
                case .file:
                    return item.fileName?.localizedCaseInsensitiveContains(q) ?? false
                case .image:
                    // OCRテキストも検索対象
                    return item.ocrText?.localizedCaseInsensitiveContains(q) ?? false
                }
            }
        }
    }

    enum Action {
        case addItem(ClipboardItem)
        case sharedItemSaved(ClipboardItem, removedIDs: Set<UUID>)
        case removeItems(IndexSet)
        case clearAll
        case pasteItem(ClipboardItem)
        case copyItem(ClipboardItem)
        case copyTransformedText(String, TextTransform)
        case toggleFavorite(ClipboardItem)
        case updateSearchText(String)
        case selectCategory(ItemCategory?)
        case updateItemOCR(id: UUID, ocrText: String, category: ItemCategory?)
        case startMonitoring
        case stopMonitoring
        case checkClipboard
        case onAppear
        case appDidBecomeActive
        case appDidEnterBackground
        case requestClipboardPermission
        case dismissPermissionAlert
        case pipStateChanged(Bool)
        case flushPendingPiPItems
        case showImagePreview(ClipboardItem)
        case dismissImagePreview
        case loadItems
        case itemsLoaded([ClipboardItem]?)
        case saveItems
        /// CloudKitのリモート変更通知の購読を開始する（issue #102）
        case observeRemoteChanges
        /// 他端末の変更が取り込まれた。少し待ってから履歴を再読込する（issue #102）
        case remoteChangeDetected
        /// 課金画面を出す。sourceは計測用（issue #109）
        case showPaywall(PaywallSource)
        /// View側の@Stateシートで課金画面を出したときの計測だけを行う（issue #109）
        case paywallShownLocally(PaywallSource)
        case dismissPaywall
        case updateProStatus
        case requestReview
        /// 起動時のレビュー判定。App Open広告の結果を待ってから送る
        case checkReviewTrigger(AppReview.Trigger, didShowAppOpenAd: Bool = false)
        /// 自動の課金案内の判定（issue #115）。起動時はこの後にレビュー判定へ進む
        /// - thenCheckReview: 出さなかったときにレビュー判定へ進むか（起動時のみ true）
        case checkAutoPaywall(didShowAppOpenAd: Bool, lastFullScreenAdAt: Date?, thenCheckReview: Bool)
        case satisfactionPromptShown
        case satisfactionResponsePositive
        case satisfactionResponseNegative
        case dismissSatisfactionPrompt
        case dismissFeedbackForm
        case loadTrash
        case trashLoaded([ClipboardItem])
        case saveTrash
        case restoreItem(ClipboardItem)
        case permanentlyDeleteItem(ClipboardItem)
        case emptyTrash
        case loadSnippets
        case snippetsLoaded([Snippet]?)
        case saveSnippets
        case saveCreatedSnippet
        case addSnippet(title: String, content: String)
        case updateSnippet(Snippet)
        case copySnippet(UUID)
        case clearSnippetCopyFeedback
        case deleteSnippets(IndexSet)
        case moveSnippets(IndexSet, Int)
        /// タブが切り替わった。全画面広告を出すならこの自然な遷移点で出す
        case tabChanged
    }

    @Dependency(\.continuousClock) var clock
    @Dependency(\.pipClient) var pip
    @Dependency(\.clipboardRepository) var repository
    @Dependency(\.snippetRepository) var snippetRepository
    @Dependency(\.snippetSaveTelemetry) var snippetSaveTelemetry
    @Dependency(\.interstitialAd) var interstitialAd
    @Dependency(\.systemReview) var systemReview
    @Dependency(\.appOpenAd) var appOpenAd
    @Dependency(\.pendingItemBuffer) var pendingBuffer
    @Dependency(\.remoteChange) var remoteChange
    @Dependency(\.syncStatus) var syncStatus
    @Dependency(\.paywallAnalytics) var paywallAnalytics
    @Dependency(\.autoPaywall) var autoPaywall
    @Dependency(\.date) var date
    @Dependency(\.locale) var locale
    @Dependency(\.timeZone) var timeZone
    private enum CancelID { case monitoring, remoteChangeObservation, remoteChangeReload, snippetCopyFeedback }

    /// CloudKitの初期インポート時はリモート変更通知がバースト的に飛ぶため、
    /// 最後の通知からこの時間だけ待ってから1回だけ再読込する。
    private static let remoteChangeReloadDebounce: Duration = .milliseconds(500)

    private static let logger = Logger(subsystem: "com.clipkit", category: "Clipboard")

    /// クリップボード許可アラートを閉じたあと、見送っていた自動の課金案内を判定し直す
    /// （issue #115）。アラートが閉じきってから出すため少し待つ
    private func recheckDeferredAutoPaywall(_ state: inout State) -> Effect<Action> {
        guard state.isAutoPaywallDeferred else { return .none }
        state.isAutoPaywallDeferred = false
        return .run { send in
            try await clock.sleep(for: .seconds(1))
            let lastFullScreenAdAt = await autoPaywall.lastFullScreenAdAt()
            await send(.checkAutoPaywall(
                didShowAppOpenAd: false,
                lastFullScreenAdAt: lastFullScreenAdAt,
                thenCheckReview: false
            ))
        }
    }

    // 並び替え・削除後にsortOrderをインデックスで振り直す
    private static func renumberSnippets(_ snippets: inout [Snippet]) {
        for index in snippets.indices {
            snippets[index].sortOrder = Int64(index)
        }
    }

    private static func isEarlierInHistory(_ lhs: ClipboardItem, _ rhs: ClipboardItem) -> Bool {
        if lhs.isFavorite != rhs.isFavorite { return lhs.isFavorite }
        return lhs.timestamp > rhs.timestamp
    }

    // 画像からClipboardItemを作成（サムネイル付き）
    private static func createImageItem(from image: UIImage) async -> ClipboardItem {
        let thumbnailSize = CGSize(width: 200, height: 200)
        let thumbnail = await image.byPreparingThumbnail(ofSize: thumbnailSize)
        return ClipboardItem(image: image, thumbnail: thumbnail)
    }
    
    var body: some ReducerOf<Self> {
        Reduce { state, action in
            defer {
                switch action {
                case .itemsLoaded(nil):
                    ConversionAnalytics.shared.invalidate(history: true)
                case .snippetsLoaded(nil):
                    ConversionAnalytics.shared.invalidate(history: false)
                case .flushPendingPiPItems where state.items.isEmpty:
                    break
                case .itemsLoaded, .addItem, .sharedItemSaved, .removeItems, .restoreItem,
                     .toggleFavorite, .flushPendingPiPItems, .clearAll:
                    ConversionAnalytics.shared.inventory(
                        history: state.items.count, favorites: state.items.lazy.filter(\.isFavorite).count,
                        oldest: state.items.lazy.map(\.timestamp).min(), snippets: nil, free: !state.isProUser
                    )
                case .snippetsLoaded, .addSnippet, .deleteSnippets:
                    ConversionAnalytics.shared.inventory(
                        history: nil, favorites: nil, oldest: nil, snippets: state.snippets.count, free: !state.isProUser
                    )
                case .updateProStatus:
                    ConversionAnalytics.shared.inventory(
                        history: nil, favorites: nil, oldest: nil, snippets: nil, free: !state.isProUser
                    )
                default: break
                }
            }
            switch action {
            case let .addItem(item):
                state.items.insert(item, at: 0)
                // 履歴件数制限を適用（無料版: 20件、Pro: 無制限）
                //
                // あふれた分は「新しい順に上限件数だけ残す」という端末に依存しない規則で
                // 決まるため、複数端末が同じ同期済みデータから同じ結論に収束する。
                // 削除は必ず対象IDを指定して行う（issue #102）。
                // 他端末から一度に多数のアイテムが同期されてくると1件では足りないので、
                // 超過分すべてを対象にする。
                let limit = min(state.maxHistoryCount, state.maxItems)
                var overflowItems: [ClipboardItem] = []
                if state.items.count > limit {
                    let overflowCount = state.items.count - limit
                    overflowItems = Array(state.items.suffix(overflowCount))
                    state.items.removeLast(overflowCount)
                }
                if !overflowItems.isEmpty {
                    ConversionAnalytics.shared.log("free_limit_overflow", ["ck_limit": "history"])
                }
                state.captureCount += 1
                UserDefaults.standard.set(state.captureCount, forKey: "clipkit.captureCount")
                let latestItems = Array(state.items.prefix(5))
                let newItem = item
                let pipEffect: Effect<Action> = .run { _ in await pip.updateItems(latestItems) }

                guard !state.isPiPActive else {
                    // PiP中はCoreData書き込み（CloudKit同期のトリガー）を避け、
                    // 軽量なローカルチェックポイントのみ即時に行う。
                    // あふれたアイテムの削除も次回の.saveItems（差分ベース保存）で
                    // 自然にプルーニングされるため、ここでは明示的に削除しない。
                    // 本保存はPiP終了時（.flushPendingPiPItems）にまとめて行う。
                    pendingBuffer.append(newItem)
                    return pipEffect
                }

                let deleteOverflowEffect: Effect<Action> = overflowItems.isEmpty ? .none : .run { _ in
                    for removed in overflowItems {
                        do {
                            try await repository.deleteItem(removed)
                        } catch {
                            Self.logger.error("Failed to delete overflow item: \(error.localizedDescription)")
                        }
                    }
                }

                return .merge(
                    .send(.saveItems),
                    .run { _ in
                        do {
                            try await repository.saveAndSync(newItem)
                        } catch {
                            Self.logger.error("Failed to saveAndSync item: \(error.localizedDescription)")
                        }
                    },
                    deleteOverflowEffect,
                    pipEffect
                )

            case let .sharedItemSaved(item, removedIDs):
                state.items.removeAll { removedIDs.contains($0.id) }
                if !state.items.contains(where: { $0.id == item.id }) {
                    state.items.append(item)
                }
                state.items.sort(by: Self.isEarlierInHistory)
                let latestItems = Array(state.items.prefix(5))
                return .run { _ in await pip.updateItems(latestItems) }

            case let .removeItems(indexSet):
                if state.isProUser {
                    // Proユーザー: ゴミ箱へ移動
                    for index in indexSet {
                        if index < state.items.count {
                            var trashed = state.items[index]
                            trashed.deletedAt = Date()
                            state.trashedItems.insert(trashed, at: 0)
                        }
                    }
                    state.items.remove(atOffsets: indexSet)
                    let afterRemove = Array(state.items.prefix(5))
                    return .merge(
                        .send(.saveItems), .send(.saveTrash),
                        .run { _ in await pip.updateItems(afterRemove) }
                    )
                } else {
                    let toDelete = indexSet.compactMap { $0 < state.items.count ? state.items[$0] : nil }
                    state.items.remove(atOffsets: indexSet)
                    let afterRemove = Array(state.items.prefix(5))
                    return .merge(
                        .send(.saveItems),
                        .run { _ in await pip.updateItems(afterRemove) },
                        .run { _ in
                            for item in toDelete {
                                do {
                                    try await repository.deleteItem(item)
                                } catch {
                                    Self.logger.error("Failed to delete item: \(error.localizedDescription)")
                                }
                            }
                        }
                    )
                }

            case .clearAll:
                if state.isProUser {
                    // Proユーザー: すべてゴミ箱へ移動
                    let now = Date()
                    let newTrashed = state.items.map { item -> ClipboardItem in
                        var t = item; t.deletedAt = now; return t
                    }
                    state.trashedItems.insert(contentsOf: newTrashed, at: 0)
                    state.items.removeAll()
                    return .merge(
                        .send(.saveItems), .send(.saveTrash),
                        .run { _ in await pip.updateItems([]) }
                    )
                } else {
                    state.items.removeAll()
                    return .merge(
                        .send(.saveItems),
                        .run { _ in await pip.updateItems([]) },
                        .run { _ in
                            do {
                                try await repository.clearAll()
                            } catch {
                                Self.logger.error("Failed to clear all items: \(error.localizedDescription)")
                            }
                        }
                    )
                }
                
            case let .copyItem(item):
                // クリップボードにセットし、履歴の先頭に移動
                switch item.type {
                case .text:
                    UIPasteboard.general.string = item.textContent
                case .url:
                    UIPasteboard.general.url = item.url
                case .image:
                    if let image = item.thumbnail {
                        UIPasteboard.general.image = image
                    }
                case .file:
                    break
                }
                state.lastChangeCount = UIPasteboard.general.changeCount
                state.clipboardReadFailed = false
                // 履歴の先頭に移動（タイムスタンプ更新）
                if let index = state.items.firstIndex(where: { $0.id == item.id }) {
                    var updated = state.items[index]
                    updated.timestamp = Date()
                    state.items.remove(at: index)
                    state.items.insert(updated, at: 0)
                }
                state.copyCount += 1
                UserDefaults.standard.set(state.copyCount, forKey: "clipkit.copyCount")
                ConversionAnalytics.shared.log("copy_item", ["item_type": item.type.rawValue])
                let afterCopy = Array(state.items.prefix(5))
                let isProUser = state.isProUser
                let pipEffect: Effect<Action> = .run { _ in await pip.updateItems(afterCopy) }
                return .merge(
                    .send(.saveItems),
                    pipEffect,
                    .run { _ in await interstitialAd.onItemPasted(isProUser) }
                )

            case let .copySnippet(id):
                // Resolve the current item by identity so stale/deleted rows cannot copy old text.
                guard let snippet = state.snippets.first(where: { $0.id == id }),
                      !snippet.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    return .none
                }
                UIPasteboard.general.string = SnippetVariableExpander.expand(
                    snippet.content, date: date.now, locale: locale, timeZone: timeZone
                )
                // Our own copy must not be re-imported as a new captured history item.
                state.lastChangeCount = UIPasteboard.general.changeCount
                state.clipboardReadFailed = false
                state.copiedSnippetID = id
                ConversionAnalytics.shared.log("snippet_copy")
                // Do not send titles, content, IDs, or expanded variables to Analytics.
                // Existing copy_item means history reuse; this is a distinct local operation.
                return .run { send in
                    try await clock.sleep(for: .seconds(2))
                    await send(.clearSnippetCopyFeedback)
                }
                .cancellable(id: CancelID.snippetCopyFeedback, cancelInFlight: true)

            case .clearSnippetCopyFeedback:
                state.copiedSnippetID = nil
                return .none

            case let .copyTransformedText(text, transform):
                // 変換後テキストをクリップボードへ。lastChangeCount は更新せず、
                // 監視ループに新規履歴アイテムとして取り込ませる
                UIPasteboard.general.string = text
                state.copyCount += 1
                UserDefaults.standard.set(state.copyCount, forKey: "clipkit.copyCount")
                Analytics.logEvent("transform_copy", parameters: ["transform": transform.rawValue])
                let isProUser = state.isProUser
                return .run { _ in await interstitialAd.onItemPasted(isProUser) }

            case .tabChanged:
                // コピー直後（＝他アプリへ移る瞬間）を塞がないよう、全画面広告は
                // タブ切り替えという自然な遷移点まで保留してからここで出す
                let isProUser = state.isProUser
                return .run { _ in await interstitialAd.showPendingAd(isProUser) }

            case let .pasteItem(item):
                switch item.type {
                case .text:
                    UIPasteboard.general.string = item.textContent
                case .url:
                    UIPasteboard.general.url = item.url
                case .image:
                    if let image = item.thumbnail {
                        UIPasteboard.general.image = image
                    }
                case .file:
                    break
                }
                let isProUser = state.isProUser
                return .run { _ in await interstitialAd.onItemPasted(isProUser) }

            case let .toggleFavorite(item):
                // 無料ユーザーはお気に入り10件まで
                if !state.isProUser {
                    let currentFavoriteCount = state.items.filter { $0.isFavorite }.count
                    let isCurrentlyFavorite = state.items.first(where: { $0.id == item.id })?.isFavorite ?? false
                    // 解除は常に可能。追加は10件未満のときのみ
                    if !isCurrentlyFavorite && currentFavoriteCount >= State.freeFavoriteLimit {
                        return .send(.showPaywall(.favoriteLimit))
                    }
                }

                if let index = state.items.firstIndex(where: { $0.id == item.id }) {
                    let newValue = !state.items[index].isFavorite
                    Analytics.logEvent("toggle_favorite", parameters: ["is_favorite": newValue])
                    state.items[index].isFavorite.toggle()
                    // お気に入りの状態が変わったらソート
                    state.items.sort { lhs, rhs in
                        // お気に入りを先頭に
                        if lhs.isFavorite != rhs.isFavorite {
                            return lhs.isFavorite
                        }
                        // 同じお気に入り状態なら日時でソート
                        return lhs.timestamp > rhs.timestamp
                    }
                    let afterToggle = Array(state.items.prefix(5))
                    return .merge(
                        .send(.saveItems),
                        .run { _ in await pip.updateItems(afterToggle) }
                    )
                }
                return .none

            case let .updateSearchText(text):
                state.searchText = text
                return .none

            case let .selectCategory(category):
                state.selectedCategory = category
                return .none

            case let .updateItemOCR(id, ocrText, category):
                if let index = state.items.firstIndex(where: { $0.id == id }) {
                    state.items[index].ocrText = ocrText
                    if let cat = category {
                        state.items[index].category = cat
                    }
                }
                // PiP中はCoreData書き込みを避ける（.flushPendingPiPItemsで後からまとめて保存される）
                guard !state.isPiPActive else { return .none }
                return .send(.saveItems)

            case .startMonitoring:
                guard !state.isMonitoring else {
                    Self.logger.warning("Already monitoring")
                    return .none
                }
                Self.logger.info("Starting clipboard monitoring...")
                state.isMonitoring = true
                // PiPは手動で起動する
                // PiPManager.shared.startPiP()

                return .merge(
                    .send(.checkClipboard),
                    .run { send in
                        await withTaskGroup(of: Void.self) { group in
                            // アプリの状態変化を監視
                            group.addTask {
                                for await _ in NotificationCenter.default.notifications(named: UIApplication.didBecomeActiveNotification) {
                                    await send(.appDidBecomeActive)
                                }
                            }

                            group.addTask {
                                for await _ in NotificationCenter.default.notifications(named: UIApplication.didEnterBackgroundNotification) {
                                    await send(.appDidEnterBackground)
                                }
                            }

                            // 1秒ごとにクリップボードをチェック
                            group.addTask {
                                for await _ in clock.timer(interval: .seconds(1)) {
                                    await send(.checkClipboard)
                                }
                            }
                        }
                    }
                    .cancellable(id: CancelID.monitoring)
                )
                
            case .stopMonitoring:
                // An explicit stop also wins over an in-flight initial history load.
                state.hasInitializedMonitoring = true
                state.startMonitoringAfterInitialLoad = false
                guard state.isMonitoring else { return .none }
                state.isMonitoring = false
                return .merge(
                    .cancel(id: CancelID.monitoring),
                    .run { _ in await pip.stopPiP() }
                )
                
            case .checkClipboard:
                // PiPモード中はバックグラウンドでもチェックを試みる
                // 通常モードではアプリがアクティブな時のみチェック
                guard state.isAppActive || state.isPiPActive else {
                    Self.logger.debug("Skipping clipboard check - app not active and PiP not active")
                    return .none
                }

                let currentChangeCount = UIPasteboard.general.changeCount
                let lastChangeCount = state.lastChangeCount
                guard currentChangeCount != lastChangeCount else {
                    return .none
                }

                Self.logger.info("Change detected! Count: \(currentChangeCount) (was: \(lastChangeCount))")
                state.lastChangeCount = currentChangeCount
                state.clipboardReadFailed = false

                // 画像をチェック（優先度：高）
                if let image = UIPasteboard.general.image {
                    Self.logger.info("Got image from clipboard")
                    // changeCountで同じコピーの再取得を防ぐ。画像サイズだけでは同一性を判断できない。
                    let isPiPActive = state.isPiPActive
                    return .run { send in
                        let item = await Self.createImageItem(from: image)
                        await send(.addItem(item))
                        // PiP中はVisionによる重いOCR処理を避ける。背景実行のタイムアウトで
                        // プロセスごと強制終了されるのを防ぐため（OCR検索は次回起動時に取りこぼす）。
                        guard !isPiPActive else { return }
                        // OCRをバックグラウンドで実行してアイテムを更新
                        if let text = await ClipboardItemAnalyzer.extractText(from: image), !text.isEmpty {
                            let cat = ClipboardItemAnalyzer.category(for: text)
                            await send(.updateItemOCR(id: item.id, ocrText: text, category: cat))
                        }
                    }
                }

                // Some apps copy selected messages as separate pasteboard items.
                // Preserve every message before the single-URL fallback can discard text.
                if let strings = UIPasteboard.general.strings, strings.count > 1 {
                    let content = strings.joined(separator: "\n")
                    if let lastItem = state.items.first,
                       lastItem.type == .text,
                       lastItem.textContent == content {
                        return .none
                    }
                    var item = ClipboardItem(content: content)
                    item.category = ClipboardItemAnalyzer.category(for: content)
                    return .send(.addItem(item))
                }

                // URLをチェック
                if let url = UIPasteboard.general.url {
                    // URLそのものはログに残さない（issue #69）。
                    // .info はシステムログに永続化され、Macに接続したデバイスから
                    // log collect / Console.app で読めるため、URLに含まれる
                    // トークンやセッションIDが漏れる経路になっていた。
                    Self.logger.info("Got URL from clipboard")
                    if let lastItem = state.items.first,
                       lastItem.type == .url,
                       lastItem.url == url {
                        Self.logger.debug("Skipping duplicate URL")
                        return .none
                    }
                    var item = ClipboardItem(url: url)
                    item.category = .url
                    return .send(.addItem(item))
                }

                // テキストをチェック
                if let content = UIPasteboard.general.string {
                    // 本文はログに残さず、診断に必要な長さだけを残す（issue #69）。
                    // クリップボードにはパスワード・2FAコード・APIトークンが入りうる。
                    Self.logger.info("Got text content from clipboard (\(content.count) chars)")
                    if let lastItem = state.items.first,
                       lastItem.type == .text,
                       lastItem.textContent == content {
                        Self.logger.debug("Skipping duplicate text")
                        return .none
                    }
                    var item = ClipboardItem(content: content)
                    item.category = ClipboardItemAnalyzer.category(for: content)
                    return .send(.addItem(item))
                }

                // A nil payload does not prove that this copy is empty: permission or
                // background restrictions may also hide its type metadata. Consume the
                // count for this session, but allow one retry after a real background trip.
                state.clipboardReadFailed = true
                Self.logger.debug("No readable clipboard payload; awaiting foreground retry")

                return .none
                
            case .appDidBecomeActive:
                if !state.isAppActive && state.clipboardReadFailed {
                    state.lastChangeCount = -1
                    state.clipboardReadFailed = false
                }
                state.isAppActive = true
                return .concatenate(
                    .send(.flushPendingPiPItems),
                    state.isMonitoring ? .send(.checkClipboard) : .none
                )
                
            case .appDidEnterBackground:
                state.isAppActive = false
                // 設定で許可を変更して戻った場合は同じコピーを再確認する。
                // 毎秒のタイマーや許可ダイアログの復帰では再試行しない。
                if state.clipboardReadFailed {
                    state.lastChangeCount = -1
                    state.clipboardReadFailed = false
                }
                return .none
                
            case .onAppear:
                if !state.hasInitializedMonitoring {
                    state.hasInitializedMonitoring = true
                    state.startMonitoringAfterInitialLoad = true
                }
                var effects: [Effect<Action>] = [
                    .send(.updateProStatus),
                    .send(.loadItems),
                    .send(.loadTrash),
                    .send(.loadSnippets),
                    .send(.observeRemoteChanges)
                ]
                // 起動回数のカウント自体は AppDelegate（プロセス起動時に1回）で行う。
                // ここではその値を読むだけにする。onAppearは複数のタブから
                // 複数回送られてくるため、ここで数えると二重計上になる（issue #105）。
                if !state.hasCountedLaunch {
                    state.hasCountedLaunch = true
                    state.launchCount = AppReview.launchCount()
                    // 月1課金案内の猶予期間の起点（issue #115）
                    autoPaywall.recordFirstSeenIfNeeded()
                    // App Open広告を出すかどうかが確定してから判定する（全画面広告の上に被せない）。
                    // 課金案内 → 出さなければレビュー依頼、の順に1起動で1つだけ出す
                    effects.append(.run { send in
                        let didShowAppOpenAd = await appOpenAd.coldStartDidShowAd()
                        let lastFullScreenAdAt = await autoPaywall.lastFullScreenAdAt()
                        await send(.checkAutoPaywall(
                            didShowAppOpenAd: didShowAppOpenAd,
                            lastFullScreenAdAt: lastFullScreenAdAt,
                            thenCheckReview: true
                        ))
                    })
                }
                return .merge(effects)

            case .requestClipboardPermission:
                state.showPermissionAlert = false
                state.hasRequestedPermission = true
                UserDefaults.standard.set(true, forKey: "hasRequestedClipboardPermission")

                // クリップボードアクセスを試みて、システムの確認ダイアログを表示
                if let strings = UIPasteboard.general.strings, !strings.isEmpty {
                    let item = ClipboardItem(content: strings.joined(separator: "\n"))
                    return .merge(.send(.addItem(item)), recheckDeferredAutoPaywall(&state))
                }
                return recheckDeferredAutoPaywall(&state)

            case .dismissPermissionAlert:
                state.showPermissionAlert = false
                return recheckDeferredAutoPaywall(&state)

            case let .checkAutoPaywall(didShowAppOpenAd, lastFullScreenAdAt, thenCheckReview):
                let reviewEffect: Effect<Action> = thenCheckReview
                    ? .send(.checkReviewTrigger(.launch, didShowAppOpenAd: didShowAppOpenAd))
                    : .none
                let record = autoPaywall.load()
                // 何も記録が無ければ出ないことが確定しているので時計を読まない
                guard record.onboardingTrialPending || record.firstSeenAt != nil else { return reviewEffect }
                // クリップボード許可アラート（未回答なら起動のたびに、履歴の読込後に出る）と重ねない。
                // 閉じたあとに判定し直す。判定し直す回（起動時以外）は「後で」を選んで閉じた後なので
                // 未回答でもアラートは出ていない
                let isLaunchCheck = thenCheckReview
                let isPermissionAlertPending = state.showPermissionAlert
                    || (isLaunchCheck && !state.hasRequestedPermission)
                let hasCompetingPrompt = state.showPaywall
                    || state.showSatisfactionPrompt
                    || isPermissionAlertPending
                let now = date.now
                let decision = AutoPaywallPolicy.decide(
                    now: now,
                    isPro: state.isProUser,
                    isForeground: state.isAppActive && !state.isPiPActive,
                    hasCompetingPrompt: hasCompetingPrompt,
                    didShowAppOpenAd: didShowAppOpenAd,
                    lastFullScreenAdAt: lastFullScreenAdAt,
                    record: record
                )
                Self.logger.info("Auto paywall decision: \(String(describing: decision))")
                state.isAutoPaywallDeferred = decision == .skip(.competingPrompt) && isPermissionAlertPending
                // オンボーディング直後のトライアル案内は1回だけ。許可アラート待ち以外は出しても見送っても消す
                if record.onboardingTrialPending, decision != .skip(.competingPrompt) {
                    autoPaywall.clearOnboardingTrial()
                }
                guard case let .show(source) = decision else { return reviewEffect }
                autoPaywall.markShown(now)
                // 課金案内を出した起動ではレビュー依頼を重ねない
                return .send(.showPaywall(source))

            case let .pipStateChanged(isActive):
                Self.logger.info("PiP state changed: \(isActive)")
                state.isPiPActive = isActive
                guard !isActive else { return .none }
                return .send(.flushPendingPiPItems)

            case .flushPendingPiPItems:
                let pending = pendingBuffer.load()
                guard !pending.isEmpty else { return .none }

                let existingIDs = Set(state.items.map(\.id))
                let newOnes = pending.filter { !existingIDs.contains($0.id) }
                var overflowItems: [ClipboardItem] = []
                if !newOnes.isEmpty {
                    state.items.insert(contentsOf: newOnes, at: 0)
                    state.items.sort(by: Self.isEarlierInHistory)
                    let limit = min(state.maxHistoryCount, state.maxItems)
                    if state.items.count > limit {
                        let overflowCount = state.items.count - limit
                        overflowItems = Array(state.items.suffix(overflowCount))
                        state.items.removeLast(overflowCount)
                    }
                }
                pendingBuffer.clear()

                // 保存が非破壊になったため、あふれた分はここでも明示的に削除する
                // （issue #102。以前は保存側が「配列に無いもの」を消していた）
                let deleteOverflowEffect: Effect<Action> = overflowItems.isEmpty ? .none : .run { _ in
                    for removed in overflowItems {
                        do {
                            try await repository.deleteItem(removed)
                        } catch {
                            Self.logger.error("Failed to delete overflow item: \(error.localizedDescription)")
                        }
                    }
                }

                let latestItems = Array(state.items.prefix(5))
                return .merge(
                    .send(.saveItems),
                    deleteOverflowEffect,
                    .run { _ in await pip.updateItems(latestItems) }
                )

            case let .showImagePreview(item):
                state.selectedImageItem = item
                return .none

            case .dismissImagePreview:
                state.selectedImageItem = nil
                return .none

            case .loadItems:
                return .run { send in
                    do {
                        let items = try await repository.load()
                        await send(.itemsLoaded(items))
                    } catch {
                        Self.logger.error("Failed to load items: \(error.localizedDescription)")
                        await send(.itemsLoaded(nil))
                    }
                }


            case let .itemsLoaded(loaded):
                let items = loaded ?? []
                let shouldStartMonitoring = state.startMonitoringAfterInitialLoad
                state.startMonitoringAfterInitialLoad = false
                state.items = items.sorted(by: Self.isEarlierInHistory)
                Self.logger.info("Loaded \(items.count) items from storage")

                if !state.hasRequestedPermission {
                    state.showPermissionAlert = true
                }

                let latestItems = Array(state.items.prefix(5))
                return .merge(
                    .run { _ in await pip.updateItems(latestItems) },
                    // 前回起動時にPiP中で本保存できず退避されたアイテムがあれば復旧する
                    .send(.flushPendingPiPItems),
                    shouldStartMonitoring ? .send(.startMonitoring) : .none
                )

            case .saveItems:
                let items = state.items
                return .run { _ in
                    do {
                        try await repository.save(items)
                    } catch {
                        Self.logger.error("Failed to save items: \(error.localizedDescription)")
                    }
                }

            case .observeRemoteChanges:
                // 同じ購読が二重に走らないよう cancelInFlight で置き換える
                return .run { send in
                    for await _ in remoteChange.changes() {
                        await send(.remoteChangeDetected)
                    }
                }
                .cancellable(id: CancelID.remoteChangeObservation, cancelInFlight: true)

            case .remoteChangeDetected:
                // 他端末の変更が届いた＝同期が動いている証拠なので、
                // 設定画面に出す「最終同期」として記録する（issue #103）
                syncStatus.recordSync()
                // バーストをまとめるため、最後の通知から一定時間待ってから再読込する
                return .run { send in
                    try await clock.sleep(for: Self.remoteChangeReloadDebounce)
                    await send(.loadItems)
                    await send(.loadTrash)
                }
                .cancellable(id: CancelID.remoteChangeReload, cancelInFlight: true)

            case let .showPaywall(source):
                if source == .favoriteLimit || source == .snippetLimit || source == .snippetsAddButton {
                    ConversionAnalytics.shared.log("free_limit_blocked", [
                        "ck_limit": source == .favoriteLimit ? "favorite" : "snippet", "source": source.rawValue
                    ])
                }
                paywallAnalytics.logShown(source)
                state.paywallSource = source
                state.showPaywall = true
                return .none

            case let .paywallShownLocally(source):
                paywallAnalytics.logShown(source)
                return .none

            case .dismissPaywall:
                state.showPaywall = false
                // Paywallを閉じた後、Pro状態を更新
                return .send(.updateProStatus)

            case .updateProStatus:
                let newProStatus = RevenueCatManager.shared.hasProAccess()
                state.isProUser = newProStatus
                Self.logger.info("Pro status updated: \(newProStatus)")
                var effects: [Effect<Action>] = []
                if !newProStatus {
                    // 無料ユーザーのみインタースティシャル広告をプリロード
                    // （ロード済みならInterstitialAdManager側でスキップされる）
                    effects.append(.run { _ in await interstitialAd.loadAd() })
                }
                return .merge(effects)

            case .loadTrash:
                return .run { send in
                    do {
                        let items = try await repository.loadTrash()
                        // 30日以上経過したアイテムを除外
                        let threshold = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
                        let valid = items.filter { ($0.deletedAt ?? Date()) >= threshold }
                        await send(.trashLoaded(valid))
                    } catch {
                        Self.logger.error("Failed to load trash: \(error.localizedDescription)")
                        await send(.trashLoaded([]))
                    }
                }

            case let .trashLoaded(items):
                state.trashedItems = items.sorted { ($0.deletedAt ?? Date()) > ($1.deletedAt ?? Date()) }
                return .none

            case .saveTrash:
                let items = state.trashedItems
                return .run { _ in
                    do {
                        try await repository.saveTrash(items)
                    } catch {
                        Self.logger.error("Failed to save trash: \(error.localizedDescription)")
                    }
                }

            case let .restoreItem(item):
                if let index = state.trashedItems.firstIndex(where: { $0.id == item.id }) {
                    var restored = state.trashedItems[index]
                    restored.deletedAt = nil
                    restored.timestamp = Date()
                    state.trashedItems.remove(at: index)
                    state.items.insert(restored, at: 0)
                }
                let afterRestore = Array(state.items.prefix(5))
                return .merge(
                    .send(.saveItems), .send(.saveTrash),
                    .run { _ in await pip.updateItems(afterRestore) }
                )

            case let .permanentlyDeleteItem(item):
                state.trashedItems.removeAll { $0.id == item.id }
                return .merge(
                    .send(.saveTrash),
                    .run { _ in
                        do {
                            try await repository.deleteItem(item)
                        } catch {
                            Self.logger.error("Failed to permanently delete item: \(error.localizedDescription)")
                        }
                    }
                )

            case .requestReview:
                return .run { _ in
                    // 事前確認オーバーレイが閉じるアニメーションの最中に呼ぶと、
                    // OSがダイアログを無言で握り潰す。消えきるまで待つ（issue #106）。
                    try? await clock.sleep(for: AppReview.Config.systemDialogDelay)
                    _ = await systemReview.request()
                }

            case let .checkReviewTrigger(trigger, didShowAppOpenAd):
                // 判定のみ。「表示した」記録は実際にシートが出た .satisfactionPromptShown で行う。
                // ここで記録してしまうと、表示されないまま条件だけ消費される事故が起きる。
                guard !state.showSatisfactionPrompt,
                      AppReview.shouldPrompt(
                        trigger: trigger,
                        launchCount: state.launchCount,
                        isForeground: state.isAppActive && !state.isPiPActive,
                        didShowAppOpenAd: didShowAppOpenAd
                      )
                else { return .none }
                state.pendingReviewTrigger = trigger
                state.showSatisfactionPrompt = true
                return .none

            case .satisfactionPromptShown:
                guard let trigger = state.pendingReviewTrigger else { return .none }
                AppReview.markShown(trigger: trigger)
                return .none

            // モーダル化にともない、閉じる責務をViewのdismissからReducerへ移した。
            // 回答したら必ずモーダルを閉じる（状態の持ち主を1つにする）。
            case .satisfactionResponsePositive:
                AppReview.markAnsweredPositively()
                state.showSatisfactionPrompt = false
                state.pendingReviewTrigger = nil
                return .send(.requestReview)

            case .satisfactionResponseNegative:
                AppReview.markAnsweredNegatively()
                state.showSatisfactionPrompt = false
                state.pendingReviewTrigger = nil
                state.showFeedbackForm = true
                return .none

            case .dismissSatisfactionPrompt:
                state.showSatisfactionPrompt = false
                state.pendingReviewTrigger = nil
                return .none

            case .dismissFeedbackForm:
                state.showFeedbackForm = false
                return .none

            case .emptyTrash:
                state.trashedItems.removeAll()
                return .merge(
                    .send(.saveTrash),
                    // 個別削除（N+1）ではなく単一トランザクションのバッチ削除を使う
                    .run { _ in
                        do {
                            try await repository.emptyTrash()
                        } catch {
                            Self.logger.error("Failed to empty trash: \(error.localizedDescription)")
                        }
                    }
                )

            // MARK: - Snippets（定型文, issue #85）

            case .loadSnippets:
                return .run { send in
                    do {
                        let snippets = try await snippetRepository.load()
                        await send(.snippetsLoaded(snippets))
                    } catch {
                        Self.logger.error("Failed to load snippets: \(error.localizedDescription)")
                        await send(.snippetsLoaded(nil))
                    }
                }

            case let .snippetsLoaded(loaded):
                let snippets = loaded ?? []
                state.snippets = snippets.sorted { $0.sortOrder < $1.sortOrder }
                return .none

            case .saveSnippets, .saveCreatedSnippet:
                let trackCreation: Bool
                if case .saveCreatedSnippet = action { trackCreation = true } else { trackCreation = false }
                let snippets = state.snippets
                return .run { _ in
                    do {
                        try await snippetRepository.save(snippets)
                        if trackCreation { snippetSaveTelemetry.completed() }
                    } catch {
                        Self.logger.error("Failed to save snippets: \(error.localizedDescription)")
                    }
                }

            case let .addSnippet(title, content):
                // 無料ユーザーは3件まで
                guard state.canAddSnippet else {
                    return .send(.showPaywall(.snippetLimit))
                }
                let snippet = Snippet(
                    title: title,
                    content: content,
                    sortOrder: Int64(state.snippets.count)
                )
                state.snippets.append(snippet)
                Analytics.logEvent("add_snippet", parameters: nil)
                return .send(.saveCreatedSnippet)

            case let .updateSnippet(snippet):
                guard let index = state.snippets.firstIndex(where: { $0.id == snippet.id }) else {
                    return .none
                }
                var updated = snippet
                updated.updatedAt = Date()
                state.snippets[index] = updated
                return .send(.saveSnippets)

            case let .deleteSnippets(indexSet):
                state.snippets.remove(atOffsets: indexSet)
                Self.renumberSnippets(&state.snippets)
                return .send(.saveSnippets)

            case let .moveSnippets(source, destination):
                state.snippets.move(fromOffsets: source, toOffset: destination)
                Self.renumberSnippets(&state.snippets)
                return .send(.saveSnippets)
            }
        }
    }
}
