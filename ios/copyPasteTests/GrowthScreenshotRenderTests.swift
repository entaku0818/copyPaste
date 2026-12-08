import XCTest
import SwiftUI
import UIKit
@testable import ClipKit

/// Run languages separately: String(localized:) in the real category editor uses the process locale.
/// -testLanguage ja -only-testing:ClipKitTests/GrowthScreenshotRenderTests/testRenderJapanese
/// -testLanguage en -only-testing:ClipKitTests/GrowthScreenshotRenderTests/testRenderEnglish
@MainActor
final class GrowthScreenshotRenderTests: XCTestCase {
    private let screens: [ScreenshotScreen] = [.clipboardHistory, .keyboardPreview, .snippets, .favorites, .widget]

    func testRenderJapanese() async throws { try await render(language: .japanese) }
    func testRenderEnglish() async throws { try await render(language: .english) }

    private func render(language: AppLanguage) async throws {
        let output = URL(fileURLWithPath: "/tmp/clipkit_growth_screenshots")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        for screen in screens {
            let raw = try await nativeSnapshot(screen: screen, language: language)
            for (device, size, scale) in [("iphone", CGSize(width: 440, height: 956), CGFloat(3)),
                                           ("ipad", CGSize(width: 1024, height: 1366), CGFloat(2))] {
                let view = AppStoreScreenshotView(caption: screen.caption(language: language), background: screen.screenshotBackground) {
                    Image(uiImage: raw).resizable().scaledToFill()
                }.frame(width: size.width, height: size.height)
                let renderer = ImageRenderer(content: view)
                renderer.proposedSize = ProposedViewSize(size)
                renderer.scale = scale
                let rendered = try XCTUnwrap(renderer.uiImage)
                let data = try XCTUnwrap(rendered.pngData())
                let filename = "\(language.rawValue)_\(device)_\(screen.rawValue).png"
                try data.write(to: output.appendingPathComponent(filename))
                XCTAssertEqual(rendered.cgImage?.width, Int(size.width * scale))
                XCTAssertEqual(rendered.cgImage?.height, Int(size.height * scale))
                print("Growth screenshot: \(filename) \(Int(size.width * scale))x\(Int(size.height * scale))")
            }
        }
    }

    private func nativeSnapshot(screen: ScreenshotScreen, language: AppLanguage) async throws -> UIImage {
        let size = CGSize(width: 430, height: 932)
        let view = screenshotContent(for: screen, language: language)
            .frame(width: size.width, height: size.height)
            .environment(\.locale, Locale(identifier: language == .japanese ? "ja" : "en"))
            .environment(\.colorScheme, .light)
        let controller = UIHostingController(rootView: view)
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.rootViewController = controller
        window.overrideUserInterfaceStyle = .light
        window.makeKeyAndVisible()
        controller.view.frame = window.bounds
        controller.view.setNeedsLayout()
        controller.view.layoutIfNeeded()
        try await Task.sleep(nanoseconds: 350_000_000)
        controller.view.layoutIfNeeded()
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            controller.view.drawHierarchy(in: controller.view.bounds, afterScreenUpdates: true)
        }
        window.isHidden = true
        return image
    }
}
