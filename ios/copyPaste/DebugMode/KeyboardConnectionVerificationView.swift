#if DEBUG && targetEnvironment(simulator)
import SwiftUI
import UIKit

/// Isolated simulator harness for exercising the installed keyboard extension.
/// Never enabled on a device or an arbitrary user's simulator.
struct KeyboardConnectionVerificationView: View {
    static var isEnabled: Bool {
        ProcessInfo.processInfo.arguments.contains("--verify-keyboard-connection")
            && (ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? "").hasPrefix("ClipKit-Growth")
    }

    static let urlID = UUID(uuidString: "E6EFB595-1530-4BA3-AE25-3C7FE27F0001")!
    static let imageID = UUID(uuidString: "E6EFB595-1530-4BA3-AE25-3C7FE27F0002")!
    @State private var mode = 0
    @State private var focusToken = 0
    @State private var command = 0
    @State private var commandToken = 0
    @State private var status = "Preparing fixtures"
    @State private var hostResult = ""

    var body: some View {
        VStack(spacing: 8) {
            Text("Keyboard connection verification").font(.headline)
            Text(status).font(.caption).accessibilityIdentifier("keyboardVerification.status")
            Picker("Host", selection: $mode) {
                Text("Normal").tag(0)
                Text("Rich").tag(1)
                Text("Secure").tag(2)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("keyboardVerification.mode")
            HStack {
                Button("Focus host") { focusToken += 1 }
                    .accessibilityIdentifier("keyboardVerification.restoreFocus")
                Button("Cleanup fixtures") { Task { await cleanup() } }
                    .accessibilityIdentifier("keyboardVerification.cleanup")
            }
            HStack {
                Button("Clear host") { mode = 0; command = 1; commandToken += 1 }
                    .accessibilityIdentifier("keyboardVerification.clear")
                Button("Long context") { mode = 0; command = 2; commandToken += 1 }
                    .accessibilityIdentifier("keyboardVerification.longContext")
                Button("Select cafe") { mode = 0; command = 3; commandToken += 1 }
                    .accessibilityIdentifier("keyboardVerification.selectCafe")
            }
            .font(.caption)
            HStack {
                Button("Fail history read") { SharedConstants.sharedDefaults?.set(true, forKey: "keyboardVerification.forceHistoryFailure") }
                    .accessibilityIdentifier("keyboardVerification.failHistory")
                Button("Recover history read") { SharedConstants.sharedDefaults?.removeObject(forKey: "keyboardVerification.forceHistoryFailure") }
                    .accessibilityIdentifier("keyboardVerification.recoverHistory")
            }.font(.caption)
            Text(hostResult).font(.caption2)
                .accessibilityIdentifier("keyboardVerification.hostResult")
            VerificationHost(mode: mode, focusToken: focusToken, command: command, commandToken: commandToken, result: $hostResult)
        }
        .padding()
        .task { await seed() }
    }

    @MainActor
    private func seed() async {
        guard Self.isEnabled else { status = "Verification disabled"; return }
        do {
            SharedConstants.sharedDefaults?.removeObject(forKey: "keyboardVerification.forceHistoryFailure")
            let renderer = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 32))
            let image = renderer.image { context in
                UIColor.blue.setFill()
                context.fill(CGRect(x: 0, y: 0, width: 32, height: 32))
            }
            let url = ClipboardItem(id: Self.urlID, url: URL(string: "https://example.com/clipkit-growth-cafe")!)
            let photo = ClipboardItem(id: Self.imageID, image: image)
            try await ClipboardStorageManager.shared.save(items: [url, photo])
            let storage = ContentCatalogStore()
            var catalog = try storage.load()
            catalog.assign(itemID: Self.urlID, categoryID: "cafe", keywords: ["カフェ", "cafe"])
            catalog.assign(itemID: Self.imageID, categoryID: "cafe", keywords: ["カフェ", "cafe"])
            try storage.save(catalog)
            status = "Fixtures ready: URL + image; existing history retained"
            focusToken += 1
        } catch { status = "Fixture error: \(error.localizedDescription)" }
    }

    @MainActor
    private func cleanup() async {
        guard Self.isEnabled else { return }
        do {
            SharedConstants.sharedDefaults?.removeObject(forKey: "keyboardVerification.forceHistoryFailure")
            let fixtures = try await ClipboardStorageManager.shared.load().filter { [Self.urlID, Self.imageID].contains($0.id) }
            for item in fixtures { try await ClipboardStorageManager.shared.deleteItem(item) }
            let storage = ContentCatalogStore()
            var catalog = try storage.load()
            catalog.assignments.removeValue(forKey: Self.urlID.uuidString)
            catalog.assignments.removeValue(forKey: Self.imageID.uuidString)
            try storage.save(catalog)
            status = "Fixtures removed; existing history retained"
        } catch { status = "Cleanup error: \(error.localizedDescription)" }
    }
}

private struct VerificationHost: UIViewControllerRepresentable {
    let mode: Int
    let focusToken: Int
    let command: Int
    let commandToken: Int
    @Binding var result: String

    func makeUIViewController(context: Context) -> VerificationHostController {
        let controller = VerificationHostController()
        controller.onResult = { value in
            DispatchQueue.main.async { result = value }
        }
        return controller
    }
    func updateUIViewController(_ controller: VerificationHostController, context: Context) {
        controller.show(mode: mode, focusToken: focusToken)
        controller.perform(command: command, token: commandToken)
    }
}

private final class VerificationHostController: UIViewController, UITextViewDelegate, UITextFieldDelegate {
    let normal = UITextView()
    let rich = UITextView()
    let secure = UITextField()
    var onResult: ((String) -> Void)?
    private var mode = -1
    private var token = -1
    private var lastCommandToken = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        for (host, identifier) in [(normal, "normalHost"), (rich, "richHost")] {
            host.accessibilityIdentifier = "keyboardVerification.\(identifier)"
            host.font = .systemFont(ofSize: 18)
            host.text = "カフェ"
            host.delegate = self
            host.layer.borderWidth = 1
            host.layer.borderColor = UIColor.systemGray.cgColor
            add(host)
        }
        rich.allowsEditingTextAttributes = true
        secure.accessibilityIdentifier = "keyboardVerification.secureHost"
        secure.isSecureTextEntry = true
        secure.borderStyle = .roundedRect
        secure.placeholder = "Secure host — system keyboard expected"
        secure.delegate = self
        add(secure)
    }

    private func add(_ host: UIView) {
        host.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host)
        NSLayoutConstraint.activate([
            host.topAnchor.constraint(equalTo: view.topAnchor),
            host.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    func show(mode: Int, focusToken: Int) {
        loadViewIfNeeded()
        guard self.mode != mode || token != focusToken else { return }
        self.mode = mode
        token = focusToken
        normal.isHidden = mode != 0
        rich.isHidden = mode != 1
        secure.isHidden = mode != 2
        let host: UIView = mode == 2 ? secure : (mode == 1 ? rich : normal)
        DispatchQueue.main.async { [weak self, weak host] in
            host?.becomeFirstResponder()
            self?.report()
        }
    }

    func perform(command: Int, token: Int) {
        guard lastCommandToken != token else { return }
        lastCommandToken = token
        switch command {
        case 1:
            normal.text = ""
        case 2:
            normal.text = String(repeating: "a", count: 395) + " cafe"
            normal.selectedRange = NSRange(location: normal.text.utf16.count, length: 0)
        case 3:
            normal.text = "prefix cafe suffix"
            normal.selectedRange = NSRange(location: 7, length: 4)
        default: break
        }
        DispatchQueue.main.async { [weak self] in
            self?.normal.becomeFirstResponder()
            self?.report()
        }
    }

    func textViewDidChange(_ textView: UITextView) { report() }
    func textViewDidChangeSelection(_ textView: UITextView) { report() }
    func textFieldDidBeginEditing(_ textField: UITextField) { report() }

    private func report() {
        var attachments = 0
        let attributed = rich.attributedText ?? NSAttributedString(string: "")
        attributed.enumerateAttribute(.attachment, in: NSRange(location: 0, length: attributed.length)) { value, _, _ in
            if value is NSTextAttachment { attachments += 1 }
        }
        // Lengths and attachment counts only; no recording of entered content.
        onResult?("normalChars=\(normal.text.count) richChars=\(rich.text.count) richAttachments=\(attachments) secureHost=\(mode == 2)")
    }
}
#endif
