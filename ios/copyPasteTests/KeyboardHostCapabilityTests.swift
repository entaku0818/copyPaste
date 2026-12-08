import XCTest
import UIKit

/// UIKit host probes; these do not establish third-party app or extension permissions.
@MainActor
final class KeyboardHostCapabilityTests: XCTestCase {
    func testImagePasteCapabilitiesForPlainAndRichTextHosts() async throws {
        let board = UIPasteboard.general
        let original = board.items
        defer { board.items = original }
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8))
        let image = renderer.image { context in
            UIColor.blue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        let data = try XCTUnwrap(image.pngData())
        board.setItems([["public.png": data]], options: [.localOnly: true])
        XCTAssertTrue(board.hasImages)
        XCTAssertNotNil(board.image)

        let field = UITextField()
        let plainView = UITextView()
        let richView = UITextView()
        richView.allowsEditingTextAttributes = true
        let fieldAccepts = field.canPaste(board.itemProviders)
        let plainAccepts = plainView.canPaste(board.itemProviders)
        let richAccepts = richView.canPaste(board.itemProviders)
        let evidence = "image paste canPaste(itemProviders): UITextField=\(fieldAccepts), plain UITextView=\(plainAccepts), rich UITextView=\(richAccepts); OS=\(UIDevice.current.systemVersion)"
        print("KEYBOARD_HOST_PROBE: \(evidence)")
        let attachment = XCTAttachment(string: evidence)
        attachment.lifetime = .keepAlways
        add(attachment)
        // A String-only field must never acquire a fake image placeholder as text.
        field.paste(nil)
        XCTAssertTrue((field.text ?? "").isEmpty)

        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let previousKeyWindow = scene?.windows.first(where: \.isKeyWindow)
        let window = scene.map { UIWindow(windowScene: $0) } ?? UIWindow(frame: UIScreen.main.bounds)
        let controller = UIViewController()
        window.rootViewController = controller
        richView.frame = CGRect(x: 0, y: 0, width: 320, height: 240)
        controller.view.addSubview(richView)
        window.makeKeyAndVisible()
        defer {
            richView.resignFirstResponder()
            window.isHidden = true
            previousKeyWindow?.makeKey()
        }
        let becameFirstResponder = richView.becomeFirstResponder()
        richView.paste(nil)
        // UIKit may asynchronously resolve the image item provider. Give that
        // operation a bounded window; record the observed result, not a promise
        // that every host implements image attachments.
        for _ in 0..<30 {
            if attachmentCount(in: richView.attributedText) > 0 { break }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        let insertion = "window-attached rich UITextView paste: firstResponder=\(becameFirstResponder), attachmentCount=\(attachmentCount(in: richView.attributedText)), attributedLength=\(richView.attributedText.length); OS=\(UIDevice.current.systemVersion); UIKit test host only, not a keyboard extension or third-party app"
        record(insertion)
    }

    func testUnattachedProxyContextProbe() {
        let keyboard = UIInputViewController()
        keyboard.loadViewIfNeeded()
        let proxy = keyboard.textDocumentProxy
        let evidence = "unattached proxy only: beforeIsNil=\(proxy.documentContextBeforeInput == nil), afterIsNil=\(proxy.documentContextAfterInput == nil), selectionIsNil=\(proxy.selectedText == nil); OS=\(UIDevice.current.systemVersion); no real extension/host connection, no supported context-length claim"
        record(evidence)
    }

    private func attachmentCount(in text: NSAttributedString?) -> Int {
        guard let text else { return 0 }
        var count = 0
        text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, _, _ in
            if value is NSTextAttachment { count += 1 }
        }
        return count
    }

    private func record(_ evidence: String) {
        print("KEYBOARD_HOST_PROBE: \(evidence)")
        let attachment = XCTAttachment(string: evidence)
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testURLTextInsertionAtCursorPreservesExistingHostText() {
        let host = UITextView()
        host.text = "お店を共有: 終わり"
        host.selectedRange = NSRange(location: 7, length: 0)
        host.insertText("https://example.com/cafe")
        XCTAssertTrue(host.text.contains("https://example.com/cafe"))
        XCTAssertTrue(host.text.hasPrefix("お店を共有:"))
        XCTAssertTrue(host.text.hasSuffix("終わり"))
    }
}
