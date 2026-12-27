import Foundation
import RevenueCat
import os.log

private let logger = Logger(subsystem: "com.entaku.clipkit", category: "RevenueCat")

/// RevenueCatを使ったサブスクリプション管理
@MainActor
final class RevenueCatManager: NSObject, ObservableObject {
    static let shared = RevenueCatManager()

    @Published private(set) var customerInfo: CustomerInfo? {
        didSet {
            let pro = customerInfo?.entitlements["pro"]
            ConversionAnalytics.shared.updateAccess(
                ConversionAnalytics.status(customerInfo), original: pro?.originalPurchaseDate,
                end: pro?.expirationDate, purchase: pro?.latestPurchaseDate
            )
        }
    }
    @Published private(set) var offerings: Offerings?
    @Published private(set) var isProUser = false
    /// 商品ID → 導入オファー（無料トライアル）の適格状態
    @Published private(set) var introEligibility: [String: IntroEligibilityStatus] = [:]

    // Entitlement ID（App Store Connectで設定するEntitlement ID）
    private let proEntitlementID = "pro"

    private override init() {
        super.init()
    }

    /// RevenueCatの初期化
    func configure() {
        // TODO: RevenueCat DashboardからAPI Keyを取得して設定
        // Purchases.logLevel = .debug // デバッグ時のみ
        Purchases.configure(withAPIKey: "appl_qEbMiTwZchIzFzsqHgQlUeqhvIK")

        // CustomerInfoの変更を監視
        Purchases.shared.delegate = self

        logger.info("RevenueCat configured")

        // 初回の状態取得
        Task {
            await fetchCustomerInfo()
            await fetchOfferings()
        }
    }

    /// ユーザー情報を取得
    func fetchCustomerInfo() async {
        do {
            let info = try await Purchases.shared.customerInfo()
            self.customerInfo = info
            let newProStatus = info.entitlements[proEntitlementID]?.isActive == true
            self.isProUser = newProStatus

            // Pro状態をApp Group UserDefaultsに保存（ウィジェット・キーボード用）
            saveProStatusToAppGroup(newProStatus)

            logger.info("Customer info fetched. Pro status: \(self.isProUser)")
        } catch {
            logger.error("Failed to fetch customer info: \(error.localizedDescription)")
        }
    }

    /// 利用可能なサブスクリプションプランを取得
    func fetchOfferings() async {
        do {
            let offerings = try await Purchases.shared.offerings()
            self.offerings = offerings
            logger.info("Offerings fetched: \(offerings.all.count) offerings")
        } catch {
            logger.error("Failed to fetch offerings: \(error.localizedDescription)")
        }
    }

    /// 導入オファー（無料トライアル）の適格判定。
    /// 判定できなかった商品は辞書に入らない＝ペイウォールでは非適格扱い（トライアルを訴求しない）
    func fetchIntroEligibility(for products: [StoreProduct]) async {
        let productIDs = products.filter { $0.subscriptionPeriod != nil }.map(\.productIdentifier)
        guard !productIDs.isEmpty else { return }
        let result = await Purchases.shared.checkTrialOrIntroDiscountEligibility(productIdentifiers: productIDs)
        introEligibility.merge(result.mapValues { $0.status }) { _, new in new }
        logger.info("Intro eligibility fetched: \(result.mapValues { $0.status.rawValue })")
    }

    /// サブスクリプション購入。エラーは投げずに結果を分類して返す（issue #113）。
    /// キャンセルは `.cancelled`、承認待ちは `.pending` になり、どちらも失敗扱いしない。
    func purchase(package: Package) async -> PurchaseOutcome {
        do {
            let result = try await Purchases.shared.purchase(package: package)
            let info = result.customerInfo
            self.customerInfo = info
            let newProStatus = info.entitlements[proEntitlementID]?.isActive == true
            self.isProUser = newProStatus

            // Pro状態をApp Group UserDefaultsに保存
            saveProStatusToAppGroup(newProStatus)

            let outcome = PurchaseOutcome.fromResult(userCancelled: result.userCancelled, isProActive: newProStatus)
            logger.info("Purchase finished: \(String(describing: outcome)). Pro status: \(self.isProUser)")
            return outcome
        } catch {
            let outcome = PurchaseOutcome.fromError(error)
            logger.error("Purchase did not complete: \(String(describing: outcome))")
            return outcome
        }
    }

    /// サブスクリプションの復元
    func restorePurchases() async throws -> CustomerInfo {
        do {
            let info = try await Purchases.shared.restorePurchases()
            self.customerInfo = info
            let newProStatus = info.entitlements[proEntitlementID]?.isActive == true
            self.isProUser = newProStatus

            // Pro状態をApp Group UserDefaultsに保存
            saveProStatusToAppGroup(newProStatus)

            logger.info("Purchases restored. Pro status: \(self.isProUser)")
            return info
        } catch {
            logger.error("Restore failed: \(error.localizedDescription)")
            throw error
        }
    }

    /// Pro状態をApp Group UserDefaultsに書き込む
    /// synchronize()でディスクへの即時フラッシュを保証（キーボード拡張がcfprefsdをバイパスして直接読むため必要）
    private func saveProStatusToAppGroup(_ status: Bool) {
        guard let defaults = SharedConstants.sharedDefaults else {
            logger.error("App Group UserDefaults unavailable - sharedDefaults is nil")
            return
        }
        defaults.set(status, forKey: SharedConstants.proStatusKey)
        defaults.synchronize()
        logger.info("Pro status written to App Group: \(status)")
    }

    /// Pro機能にアクセス可能かチェック（nonisolated - UserDefaultsから読み取り）
    nonisolated func hasProAccess() -> Bool {
        return SharedConstants.sharedDefaults?.bool(forKey: SharedConstants.proStatusKey) ?? false
    }

}

// MARK: - PurchasesDelegate
extension RevenueCatManager: PurchasesDelegate {
    nonisolated func purchases(_ purchases: Purchases, receivedUpdated customerInfo: CustomerInfo) {
        Task { @MainActor in
            self.customerInfo = customerInfo
            let newProStatus = customerInfo.entitlements[self.proEntitlementID]?.isActive == true
            self.isProUser = newProStatus

            // Pro状態をApp Group UserDefaultsに保存
            saveProStatusToAppGroup(newProStatus)

            logger.info("Customer info updated. Pro status: \(self.isProUser)")
        }
    }
}
