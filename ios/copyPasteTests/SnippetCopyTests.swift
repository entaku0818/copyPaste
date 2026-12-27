import XCTest
import UIKit
import ComposableArchitecture
@testable import ClipKit

@MainActor
final class SnippetCopyTests: XCTestCase {
    func testCopyPreservesSourceAndDoesNotCaptureOwnOutput() async {
        let snippet = Snippet(title: "Reply", content: "A complete reply\nSecond line")
        var state = ClipboardHistoryFeature.State()
        state.snippets = [snippet]
        state.clipboardReadFailed = true
        let clock = TestClock()
        let store = TestStore(initialState: state) { ClipboardHistoryFeature() } withDependencies: {
            $0.date = .constant(Date(timeIntervalSince1970: 1_720_000_000))
            $0.locale = Locale(identifier: "en_US")
            $0.timeZone = TimeZone(secondsFromGMT: 0)!
            $0.continuousClock = clock
        }
        await store.send(.copySnippet(snippet.id)) {
            $0.lastChangeCount = UIPasteboard.general.changeCount
            $0.clipboardReadFailed = false
            $0.copiedSnippetID = snippet.id
        }
        XCTAssertEqual(UIPasteboard.general.string, snippet.content)
        await store.send(.checkClipboard)
        XCTAssertTrue(store.state.items.isEmpty)
        XCTAssertEqual(store.state.snippets, [snippet])
        await clock.advance(by: .seconds(2))
        await store.receive(\.clearSnippetCopyFeedback) { $0.copiedSnippetID = nil }
        await store.finish()
    }

    func testCopyExpandsSameJapaneseAndEnglishVariablesAsKeyboard() async {
        let fixedDate = Date(timeIntervalSince1970: 1_720_000_000)
        let locale = Locale(identifier: "ja_JP")
        let zone = TimeZone(secondsFromGMT: 9 * 3600)!
        let text = "{日付} {時刻} {date} {time} {date} {name}"
        let snippet = Snippet(content: text)
        var state = ClipboardHistoryFeature.State()
        state.snippets = [snippet]
        let store = TestStore(initialState: state) { ClipboardHistoryFeature() } withDependencies: {
            $0.date = .constant(fixedDate)
            $0.locale = locale
            $0.timeZone = zone
            $0.continuousClock = ImmediateClock()
        }
        await store.send(.copySnippet(snippet.id)) {
            $0.lastChangeCount = UIPasteboard.general.changeCount
            $0.copiedSnippetID = snippet.id
        }
        XCTAssertEqual(UIPasteboard.general.string, SnippetVariableExpander.expand(
            text, date: fixedDate, locale: locale, timeZone: zone
        ))
        XCTAssertFalse(UIPasteboard.general.string!.contains("{日付}"))
        XCTAssertTrue(UIPasteboard.general.string!.contains("{name}"), "Unknown tokens match keyboard behavior")
        XCTAssertEqual(store.state.snippets.first?.content, text)
        await store.receive(\.clearSnippetCopyFeedback) { $0.copiedSnippetID = nil }
        await store.finish()
    }

    func testBlankAndDeletedSnippetDoNotOverwriteClipboardOrReportCopied() async {
        UIPasteboard.general.string = "Keep existing clipboard"
        var state = ClipboardHistoryFeature.State()
        let empty = Snippet(content: " \n\t")
        state.snippets = [empty]
        let store = TestStore(initialState: state) { ClipboardHistoryFeature() }
        await store.send(.copySnippet(empty.id))
        await store.send(.copySnippet(UUID()))
        XCTAssertEqual(UIPasteboard.general.string, "Keep existing clipboard")
        XCTAssertNil(store.state.copiedSnippetID)
        await store.finish()
    }

    func testLongTextUsesCurrentIdentityAfterReorderWithoutChangingOrder() async {
        let text = String(repeating: "Long reply with emoji 📝\n", count: 500)
        let first = Snippet(title: "A", content: "First")
        let second = Snippet(title: "B", content: text)
        var state = ClipboardHistoryFeature.State(isProUser: false)
        // Current order after a move; copying resolves identity rather than a stale index.
        let third = Snippet(content: "Third")
        let fourth = Snippet(content: "Fourth")
        // Previously saved Pro entries remain reusable; do not add a new copy paywall.
        state.snippets = [first, third, fourth, second]
        let store = TestStore(initialState: state) { ClipboardHistoryFeature() } withDependencies: {
            $0.date = .constant(Date(timeIntervalSince1970: 1_720_000_000))
            $0.locale = Locale(identifier: "en_US")
            $0.timeZone = TimeZone(secondsFromGMT: 0)!
            $0.continuousClock = ImmediateClock()
        }
        await store.send(.copySnippet(second.id)) {
            $0.lastChangeCount = UIPasteboard.general.changeCount
            $0.copiedSnippetID = second.id
        }
        XCTAssertEqual(UIPasteboard.general.string, text)
        XCTAssertEqual(store.state.snippets.map(\.id), [first.id, third.id, fourth.id, second.id])
        await store.receive(\.clearSnippetCopyFeedback) { $0.copiedSnippetID = nil }
        await store.finish()
    }

    func testRepeatedCopyRestartsFeedbackTimer() async {
        let first = Snippet(content: "First")
        let second = Snippet(content: "Second")
        var state = ClipboardHistoryFeature.State()
        state.snippets = [first, second]
        let clock = TestClock()
        let store = TestStore(initialState: state) { ClipboardHistoryFeature() } withDependencies: {
            $0.date = .constant(Date(timeIntervalSince1970: 1_720_000_000))
            $0.locale = Locale(identifier: "en_US")
            $0.timeZone = TimeZone(secondsFromGMT: 0)!
            $0.continuousClock = clock
        }
        await store.send(.copySnippet(first.id)) {
            $0.lastChangeCount = UIPasteboard.general.changeCount
            $0.copiedSnippetID = first.id
        }
        await clock.advance(by: .seconds(1))
        await store.send(.copySnippet(second.id)) {
            $0.lastChangeCount = UIPasteboard.general.changeCount
            $0.copiedSnippetID = second.id
        }
        await clock.advance(by: .seconds(1))
        XCTAssertEqual(store.state.copiedSnippetID, second.id)
        XCTAssertEqual(UIPasteboard.general.string, "Second")
        await clock.advance(by: .seconds(1))
        await store.receive(\.clearSnippetCopyFeedback) { $0.copiedSnippetID = nil }
        await store.finish()
    }
}
