import XCTest
@testable import ClipKit

/// 起動回数トリガーの回帰テスト（issue #105）。
///
/// 実機で観測された不具合: クリーンインストール後の**1回目の起動**で
/// レビュー事前確認モーダルが表示されていた。
/// 原因は `.onAppear` 起点で起動回数を数えていたことによる二重計上で、
/// 1回の起動で launchCount が 2 になり `launchCount == launchTrigger(2)` が
/// 初回で成立していた。「初回は聞かない」という設計意図が壊れていた。
final class AppReviewLaunchTriggerTests: XCTestCase {

    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        // 実UserDefaultsを汚さないよう専用スイートを使う
        suiteName = "AppReviewLaunchTriggerTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        AppReview.resetProcessStateForTesting()
        defaults.set(Date().addingTimeInterval(-Double(AppReview.Config.minimumDaysSinceFirstLaunch) * 86400), forKey: "clipkit.firstReviewEligibleUseDate")
        defaults.set(true, forKey: "hasCompletedOnboarding")
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        AppReview.resetProcessStateForTesting()
        super.tearDown()
    }

    // MARK: - 二重計上の防止

    func testIncrementLaunchCount_countsOncePerProcessEvenIfCalledTwice() {
        let first = AppReview.incrementLaunchCount(defaults: defaults)
        let second = AppReview.incrementLaunchCount(defaults: defaults)

        XCTAssertEqual(first, 1, "1回目の起動では1になること")
        XCTAssertEqual(
            second, 1,
            "同じプロセス内で2回呼ばれても増えないこと（onAppearが複数回来ても二重計上しない）"
        )
        XCTAssertEqual(AppReview.launchCount(defaults: defaults), 1)
    }

    func testLaunchCount_doesNotIncrement() {
        AppReview.incrementLaunchCount(defaults: defaults)
        _ = AppReview.launchCount(defaults: defaults)
        _ = AppReview.launchCount(defaults: defaults)

        XCTAssertEqual(
            AppReview.launchCount(defaults: defaults), 1,
            "読み取り用のlaunchCountは値を変えないこと"
        )
    }

    func testLegacyLaunchCountStartsNewDateGateWithoutBackdatingOrResettingIt() {
        let firstRun = Date(timeIntervalSince1970: 1_750_000_000)
        defaults.set(100, forKey: "clipkit.launchCount")
        defaults.removeObject(forKey: "clipkit.firstReviewEligibleUseDate")
        XCTAssertEqual(AppReview.incrementLaunchCount(defaults: defaults, now: firstRun), 101)
        XCTAssertEqual(defaults.object(forKey: "clipkit.firstReviewEligibleUseDate") as? Date, firstRun)
        XCTAssertFalse(AppReview.shouldPrompt(trigger: .launch, launchCount: 101, isForeground: true, defaults: defaults, now: firstRun))
        AppReview.resetProcessStateForTesting()
        let thirdDay = firstRun.addingTimeInterval(3 * 86_400)
        XCTAssertEqual(AppReview.incrementLaunchCount(defaults: defaults, now: thirdDay), 102)
        XCTAssertEqual(defaults.object(forKey: "clipkit.firstReviewEligibleUseDate") as? Date, firstRun)
        XCTAssertTrue(AppReview.shouldPrompt(trigger: .launch, launchCount: 102, isForeground: true, defaults: defaults, now: thirdDay))
    }

    func testThreeDayClockStartsOnlyAfterOnboardingCompleted() {
        let installedAt = Date(timeIntervalSince1970: 1_750_000_000)
        defaults.removeObject(forKey: "clipkit.firstReviewEligibleUseDate")
        defaults.set(false, forKey: "hasCompletedOnboarding")
        let initialCount = AppReview.incrementLaunchCount(defaults: defaults, now: installedAt)
        XCTAssertEqual(initialCount, 1)
        XCTAssertNil(defaults.object(forKey: "clipkit.firstReviewEligibleUseDate"))
        AppReview.resetProcessStateForTesting()
        let completedAt = installedAt.addingTimeInterval(3 * 86_400)
        defaults.set(true, forKey: "hasCompletedOnboarding")
        let count = AppReview.incrementLaunchCount(defaults: defaults, now: completedAt)
        XCTAssertEqual(count, 2)
        XCTAssertEqual(defaults.object(forKey: "clipkit.firstReviewEligibleUseDate") as? Date, completedAt)
        XCTAssertEqual(AppReview.decide(trigger: .launch, launchCount: count, isForeground: true, defaults: defaults, now: completedAt), .skip(.firstUseTooRecent))
        XCTAssertTrue(AppReview.shouldPrompt(trigger: .launch, launchCount: count, isForeground: true, defaults: defaults, now: completedAt.addingTimeInterval(3 * 86_400)))
    }

    // MARK: - 発火タイミング

    func testShouldPrompt_doesNotFireOnFirstLaunch() {
        let count = AppReview.incrementLaunchCount(defaults: defaults)

        XCTAssertFalse(
            AppReview.shouldPrompt(
                trigger: .launch, launchCount: count,
                isForeground: true, defaults: defaults
            ),
            "初回起動では事前確認を出さないこと（これが壊れていた）"
        )
    }

    func testShouldPrompt_firesOnSecondLaunch() {
        // 1回目
        AppReview.incrementLaunchCount(defaults: defaults)
        // 2回目（別プロセス相当）
        AppReview.resetProcessStateForTesting()
        let count = AppReview.incrementLaunchCount(defaults: defaults)

        XCTAssertEqual(count, 2)
        XCTAssertTrue(
            AppReview.shouldPrompt(
                trigger: .launch, launchCount: count,
                isForeground: true, defaults: defaults
            ),
            "2回目の起動では出すこと"
        )
    }

    /// 等値比較(== 2)だとカウントが飛んだユーザーは二度と当たらなくなる。
    /// しきい値以上に変えたことで取りこぼさないことを確認する。
    func testShouldPrompt_stillFiresWhenLaunchCountSkippedPastThreshold() {
        XCTAssertTrue(
            AppReview.shouldPrompt(
                trigger: .launch, launchCount: 7,
                isForeground: true, defaults: defaults
            ),
            "しきい値を超えて到達したユーザーにも出すこと"
        )
    }

    // MARK: - 2回目以降の起動ごとに判定（ナレーター方式）

    /// launchトリガーは使い切りにしない。表示後90日以内の起動では出さず、
    /// 90日経った後の起動でまた出すこと。
    func testShouldPrompt_firesAgainOnLaunchAfterCooldown() {
        let shownAt = Date()
        AppReview.markShown(trigger: .launch, defaults: defaults, now: shownAt)

        let within = Calendar.current.date(byAdding: .day, value: 89, to: shownAt) ?? shownAt
        XCTAssertFalse(
            AppReview.shouldPrompt(
                trigger: .launch, launchCount: 3,
                isForeground: true, defaults: defaults, now: within
            ),
            "表示から90日以内の起動では出さないこと"
        )

        let after = Calendar.current.date(byAdding: .day, value: 90, to: shownAt) ?? shownAt
        XCTAssertTrue(
            AppReview.shouldPrompt(
                trigger: .launch, launchCount: 9,
                isForeground: true, defaults: defaults, now: after
            ),
            "90日経った後の起動ではまた出すこと（launchトリガーは使い切りではない）"
        )
    }

    // MARK: - 既存の見送り条件が壊れていないこと

    func testShouldPrompt_neverFiresWhileBackgroundedOrInPiP() {
        XCTAssertFalse(
            AppReview.shouldPrompt(
                trigger: .launch, launchCount: 2,
                isForeground: false, defaults: defaults
            ),
            "フォアグラウンドでないときは判定自体を行わないこと"
        )
    }

    // MARK: - #105 の再現シナリオ

    /// issue #105 のタイトルそのままの回帰テスト:
    /// 「2回しか起動していないのに launchCount が 3 になる」。
    ///
    /// 旧実装は `.onAppear` 起点で数えており、ContentView の TabView が
    /// MonitoringView と ClipboardHistoryView の2つの `.onAppear` を送るため、
    /// 1回の起動で2回 `incrementLaunchCount` が呼ばれていた。
    /// 「起動2回 × タブ2枚 = 4回呼ばれる」状況を再現し、それでも
    /// launchCount が起動回数ぶん（=2）にしかならないことを固定する。
    ///
    /// 修正前（プロセス内ガードなし）の実装ではここが 4 になって落ちる。
    func testLaunchCount_doesNotInflateWhenOnAppearFiresFromMultipleTabs() {
        // 1回目の起動: 2つのタブが .onAppear を送る
        AppReview.incrementLaunchCount(defaults: defaults)
        AppReview.incrementLaunchCount(defaults: defaults)
        XCTAssertEqual(
            AppReview.launchCount(defaults: defaults), 1,
            "1回の起動でタブが2枚 .onAppear を送っても、起動回数は1のままであること"
        )

        // 2回目の起動（別プロセス）: 同じく2つのタブが .onAppear を送る
        AppReview.resetProcessStateForTesting()
        AppReview.incrementLaunchCount(defaults: defaults)
        AppReview.incrementLaunchCount(defaults: defaults)

        XCTAssertEqual(
            AppReview.launchCount(defaults: defaults), 2,
            "2回しか起動していないなら launchCount は 2 であること（#105 は 3 以上になっていた）"
        )
    }

    /// 二重計上したカウントでも launch トリガーを取りこぼさないこと。
    ///
    /// 旧実装は `launchCount == Config.launchTrigger` の等値比較だったため、
    /// カウントが飛んだユーザーは**二度と**このトリガーに当たらなかった。
    /// 上の二重計上を直したうえで、なお飛んだ場合の保険も効いていることを固定する。
    func testShouldPrompt_isNotLostEvenIfLaunchCountWasInflated() {
        // すでに二重計上でカウントが 3 まで進んでしまっている端末を想定
        defaults.set(3, forKey: "clipkit.launchCount")

        XCTAssertTrue(
            AppReview.shouldPrompt(
                trigger: .launch,
                launchCount: AppReview.launchCount(defaults: defaults),
                isForeground: true, defaults: defaults
            ),
            "カウントが3まで進んだ既存ユーザーにも、まだ一度も出していないなら出すこと"
        )
    }
}
