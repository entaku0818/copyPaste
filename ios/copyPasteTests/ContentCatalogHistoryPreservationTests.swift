import XCTest
@testable import ClipKit

final class ContentCatalogHistoryPreservationTests: XCTestCase {
    func testAddingEditingAndDeletingCatalogPreservesExistingHistoryAndTrash() async throws {
        let storage = ClipboardStorageManager.shared
        try await storage.clearAll()
        let text = ClipboardItem(content: "legacy text")
        let url = ClipboardItem(url: URL(string: "https://example.com/saved")!)
        let image = ClipboardItem(id: UUID(), timestamp: Date(), type: .image,
                                  isFavorite: true, imageData: Data([1, 2, 3]),
                                  imageThumbnailData: Data([4, 5]), ocrText: "legacy OCR")
        let trash = ClipboardItem(content: "legacy trash")
        try await storage.save(items: [text, url, image])
        try await storage.saveTrash(items: [trash])
        let before = try await storage.load()
        let beforeTrash = try await storage.loadTrash()
        let suite = "ContentCatalogHistory.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let catalogStore = ContentCatalogStore(defaults: defaults)
        var catalog = try catalogStore.load()
        catalog.assign(itemID: image.id, categoryID: "cafe", keywords: ["メニュー"])
        try catalogStore.save(catalog)
        catalog.deleteCategory(id: "places")
        try catalogStore.save(catalog)
        let after = try await storage.load()
        let afterTrash = try await storage.loadTrash()
        XCTAssertEqual(after, before)
        XCTAssertEqual(afterTrash, beforeTrash)
        XCTAssertNil(try catalogStore.load().category(for: image))
        XCTAssertEqual(after.first(where: { $0.id == image.id })?.imageData, image.imageData)
    }
}
