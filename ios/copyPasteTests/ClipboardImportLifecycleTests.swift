import XCTest
import UIKit
import ComposableArchitecture
@testable import ClipKit

@MainActor
final class ClipboardImportLifecycleTests: XCTestCase {
    private func makeStore(_ state: ClipboardHistoryFeature.State = .init(), persistedItems: [ClipboardItem] = []) -> TestStoreOf<ClipboardHistoryFeature> {
        let store = TestStore(initialState: state) { ClipboardHistoryFeature() } withDependencies: {
            $0.continuousClock = TestClock()
            $0.clipboardRepository.load = { persistedItems }
        }
        store.exhaustivity = .off
        return store
    }

    func testInitialHistoryLoadStartsCaptureWithoutVisitingMonitoringTab() async {
        UIPasteboard.general.string = "Synthetic launch fixture"
        let persisted = ClipboardItem(content: "Synthetic persisted fixture")
        let store = makeStore(persistedItems: [persisted])
        await store.send(.onAppear)
        await store.receive(\.itemsLoaded)
        await store.receive(\.startMonitoring)
        await store.receive(\.checkClipboard)
        await store.receive(\.addItem)
        XCTAssertTrue(store.state.isMonitoring)
        XCTAssertEqual(store.state.items.map(\.textContent), ["Synthetic launch fixture", persisted.textContent])
        await store.send(.stopMonitoring)
        await store.finish()
    }

    func testExplicitStopIsNotUndoneByHistoryReload() async {
        let store = makeStore()
        await store.send(.stopMonitoring)
        await store.send(.itemsLoaded([]))
        await store.finish()
        XCTAssertFalse(store.state.isMonitoring)
    }

    func testForegroundImportsImmediatelyWithoutWaitingForTimer() async {
        UIPasteboard.general.string = "Synthetic foreground fixture"
        var state = ClipboardHistoryFeature.State()
        state.isAppActive = false
        state.isMonitoring = true
        let store = makeStore(state)
        await store.send(.appDidBecomeActive)
        await store.receive(\.checkClipboard)
        await store.receive(\.addItem)
        await store.finish()
        XCTAssertEqual(store.state.items.first?.textContent, "Synthetic foreground fixture")
    }

    func testUnavailablePiPReadRetriesSameChangeCountOnForegroundOnlyOnce() async {
        UIPasteboard.general.string = "Synthetic permitted fixture"
        var state = ClipboardHistoryFeature.State()
        state.isAppActive = false
        state.isPiPActive = true
        state.isMonitoring = true
        state.lastChangeCount = UIPasteboard.general.changeCount
        state.clipboardReadFailed = true // A denied/unavailable background read consumed this count.
        let store = makeStore(state)
        await store.send(.checkClipboard)
        XCTAssertTrue(store.state.items.isEmpty, "No repeated background reads for the same copy")
        await store.send(.appDidBecomeActive)
        await store.receive(\.checkClipboard)
        await store.receive(\.addItem)
        await store.send(.checkClipboard)
        await store.finish()
        XCTAssertEqual(store.state.items.count, 1)
        XCTAssertFalse(store.state.clipboardReadFailed)
    }

    func testBackgroundReadWithoutPayloadOrTypesIsRetriedOnReturn() async {
        UIPasteboard.general.items = []
        var state = ClipboardHistoryFeature.State()
        state.isAppActive = false
        state.isPiPActive = true
        let store = makeStore(state)
        await store.send(.checkClipboard)
        XCTAssertTrue(store.state.clipboardReadFailed)
        let consumedCount = store.state.lastChangeCount
        await store.send(.checkClipboard)
        XCTAssertEqual(store.state.lastChangeCount, consumedCount)
        await store.send(.appDidBecomeActive)
        await store.finish()
        XCTAssertEqual(store.state.lastChangeCount, -1)
        XCTAssertFalse(store.state.clipboardReadFailed)
    }

    func testNoPayloadRetainsRetryEvenWithoutForegroundTypeMetadata() async {
        UIPasteboard.general.items = []
        let store = makeStore()
        await store.send(.checkClipboard)
        XCTAssertTrue(store.state.clipboardReadFailed)
        let count = store.state.lastChangeCount
        await store.send(.checkClipboard)
        XCTAssertEqual(store.state.lastChangeCount, count)
        await store.send(.appDidEnterBackground)
        await store.send(.appDidBecomeActive)
        await store.finish()
        XCTAssertEqual(store.state.lastChangeCount, -1)
    }

    func testNoPiPBackgroundCaptureAndNoImportAfterExplicitStop() async {
        UIPasteboard.general.string = "Synthetic background fixture"
        var state = ClipboardHistoryFeature.State()
        state.isAppActive = false
        let store = makeStore(state)
        await store.send(.checkClipboard)
        XCTAssertEqual(store.state.lastChangeCount, -1)
        await store.send(.appDidBecomeActive)
        await store.finish()
        XCTAssertTrue(store.state.items.isEmpty)
    }

    func testCopyingExistingHistoryClearsOldRetryFlag() async {
        let item = ClipboardItem(content: "Synthetic reuse fixture")
        var state = ClipboardHistoryFeature.State()
        state.items = [item]
        state.isMonitoring = true
        state.clipboardReadFailed = true
        let store = makeStore(state)
        await store.send(.copyItem(item))
        XCTAssertFalse(store.state.clipboardReadFailed)
        let count = store.state.lastChangeCount
        await store.send(.appDidEnterBackground)
        await store.send(.appDidBecomeActive)
        await store.receive(\.checkClipboard)
        await store.finish()
        XCTAssertEqual(store.state.lastChangeCount, count)
        XCTAssertEqual(store.state.items.count, 1)
    }

    func testPermissionDialogReactivationDoesNotResetFailedRead() async {
        UIPasteboard.general.string = "Synthetic denied fixture"
        var state = ClipboardHistoryFeature.State()
        state.isMonitoring = true
        state.clipboardReadFailed = true
        state.lastChangeCount = UIPasteboard.general.changeCount
        let store = makeStore(state)
        await store.send(.appDidBecomeActive) // No didEnterBackground: permission alert only.
        await store.receive(\.checkClipboard)
        await store.finish()
        XCTAssertTrue(store.state.items.isEmpty)
        XCTAssertTrue(store.state.clipboardReadFailed)
    }
}
