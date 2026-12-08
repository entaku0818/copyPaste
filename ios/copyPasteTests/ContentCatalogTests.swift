import XCTest
@testable import ClipKit

final class ContentCatalogTests: XCTestCase {
    private func catalogBundle(_ language: String) throws -> Bundle {
        let url = try XCTUnwrap(Bundle.main.url(forResource: language, withExtension: "lproj"))
        return try XCTUnwrap(Bundle(url: url))
    }

    func testBuiltInDisplayNamesTranslateWithoutChangingPersistedCategory() throws {
        let english = try catalogBundle("en")
        let japanese = try catalogBundle("ja")
        let category = try XCTUnwrap(ContentCatalog.initialCategories.first { $0.id == "places" })
        let before = try JSONEncoder().encode(category)
        XCTAssertEqual(category.localizedDisplayName(bundle: english), "Shops and places")
        XCTAssertEqual(category.localizedDisplayName(bundle: japanese), "お店・場所")
        XCTAssertEqual(category.name, "お店・場所")
        XCTAssertEqual(try JSONDecoder().decode(ContentCategory.self, from: before), category)
    }

    func testCustomAndRenamedBuiltInNamesRemainUserOwnedAcrossLanguages() throws {
        let english = try catalogBundle("en")
        let japanese = try catalogBundle("ja")
        for category in [
            ContentCategory(id: "custom", name: "旅行メモ", keywords: []),
            ContentCategory(id: "places", name: "いつものお店", keywords: [])
        ] {
            XCTAssertEqual(category.localizedDisplayName(bundle: english), category.name)
            XCTAssertEqual(category.localizedDisplayName(bundle: japanese), category.name)
            XCTAssertEqual(category.nameAfterEditing(category.name, bundle: english), category.name)
        }
    }

    func testSavingUneditedTranslatedNameKeepsCanonicalValueAndExplicitRenamePersists() throws {
        let english = try catalogBundle("en")
        var catalog = ContentCatalog()
        let category = try XCTUnwrap(catalog.categories.first { $0.id == "places" })
        catalog.renameCategory(id: category.id, name: category.nameAfterEditing(category.localizedDisplayName(bundle: english), bundle: english))
        XCTAssertEqual(catalog.categories.first { $0.id == category.id }?.name, "お店・場所")
        catalog.renameCategory(id: category.id, name: category.nameAfterEditing("My places", bundle: english))
        XCTAssertEqual(catalog.categories.first { $0.id == category.id }?.name, "My places")
    }

    func testUnknownRemainsUnclassifiedAndFormatDoesNotImplyMeaning() {
        let catalog = ContentCatalog()
        XCTAssertNil(catalog.category(for: ClipboardItem(url: URL(string: "https://example.com/abc")!)))
        XCTAssertNil(catalog.category(for: ClipboardItem(content: "plain text")))
        XCTAssertEqual(catalog.category(for: ClipboardItem(url: URL(string: "https://zenn.dev/articles/123")!))?.id, "technology")
    }

    func testManualClassificationOverridesAutomaticAndDeletePreservesItem() {
        var catalog = ContentCatalog()
        let item = ClipboardItem(url: URL(string: "https://zenn.dev/articles/123")!)
        let encodedBefore = try! JSONEncoder().encode(item)
        catalog.assign(itemID: item.id, categoryID: "cafe", keywords: ["お気に入り"])
        XCTAssertEqual(catalog.category(for: item)?.id, "cafe")
        catalog.deleteCategory(id: "places")
        XCTAssertNil(catalog.category(for: item))
        XCTAssertEqual(catalog.assignment(for: item.id)?.keywords, ["お気に入り"])
        XCTAssertEqual(try! JSONDecoder().decode(ClipboardItem.self, from: encodedBefore), item)
        XCTAssertFalse(catalog.categories.contains { $0.id == "cafe" })
    }

    func testAutomaticClassificationKeepsKeywordsWithoutFreezingCategory() {
        var catalog = ContentCatalog()
        let item = ClipboardItem(url: URL(string: "https://zenn.dev/articles/123")!)
        catalog.assignAutomatically(itemID: item.id, keywords: ["調べもの"])
        XCTAssertEqual(catalog.category(for: item)?.id, "technology")
        catalog.renameCategory(id: "technology", name: "別分類", keywords: ["unmatched"])
        XCTAssertNotEqual(catalog.category(for: item)?.id, "technology")
        XCTAssertEqual(catalog.relatedItems(context: "調べもの", items: [item]).map(\.id), [item.id])
    }

    func testCustomCategoryRenameReorderAndSubcategory() {
        var catalog = ContentCatalog()
        let parent = catalog.addCategory(name: "旅行", keywords: ["旅"])
        let child = catalog.addCategory(name: "宿", parentID: parent, keywords: ["hotel"])
        catalog.renameCategory(id: child, name: "ホテル", keywords: ["hotel", " hotel "])
        catalog.moveCategory(id: child, to: 0)
        XCTAssertEqual(catalog.categories.first?.id, child)
        XCTAssertEqual(catalog.categories.first?.parentID, parent)
        XCTAssertEqual(catalog.categories.first?.name, "ホテル")
        XCTAssertEqual(catalog.categories.first?.keywords, ["hotel"])
    }

    func testRelatedItemsUsesMeaningAndRegisteredKeywordsAndNeverRecentFallback() {
        var catalog = ContentCatalog()
        let url = ClipboardItem(url: URL(string: "https://example.com/one")!)
        let image = ClipboardItem(id: UUID(), timestamp: Date(), type: .image, imageData: Data([1, 2, 3]))
        let unrelated = ClipboardItem(url: URL(string: "https://example.com/two")!)
        let text = ClipboardItem(content: "お店")
        catalog.assign(itemID: url.id, categoryID: "cafe")
        catalog.assign(itemID: image.id, categoryID: nil, keywords: ["メニュー"])
        XCTAssertEqual(catalog.relatedItems(context: "このお店", items: [unrelated, text, url]).map(\.id), [url.id])
        XCTAssertEqual(catalog.relatedItems(context: "メニュー", items: [image, url]).map(\.id), [image.id])
        XCTAssertTrue(catalog.relatedItems(context: nil, items: [url]).isEmpty)
        XCTAssertTrue(catalog.relatedItems(context: "", items: [url]).isEmpty)
        XCTAssertTrue(catalog.relatedItems(context: "無関係", items: [url]).isEmpty)
    }

    func testSingleCharacterRegisteredKeywordIsUsable() {
        var catalog = ContentCatalog()
        let image = ClipboardItem(id: UUID(), timestamp: Date(), type: .image)
        catalog.assign(itemID: image.id, categoryID: nil, keywords: ["猫"])
        XCTAssertEqual(catalog.relatedItems(context: "猫", items: [image]).map(\.id), [image.id])
        XCTAssertTrue(catalog.relatedItems(context: " ", items: [image]).isEmpty)
    }

    func testPersistenceRoundTripAndCorruptionIsNotOverwritten() throws {
        let name = "ContentCatalogTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let store = ContentCatalogStore(defaults: defaults)
        var catalog = try store.load()
        let id = UUID()
        catalog.assign(itemID: id, categoryID: nil, keywords: ["test"])
        catalog.deleteCategory(id: "products")
        try store.save(catalog)
        XCTAssertEqual(try store.load(), catalog)
        let damaged = Data("invalid".utf8)
        defaults.set(damaged, forKey: ContentCatalogStore.key)
        XCTAssertThrowsError(try store.load())
        XCTAssertThrowsError(try store.save(ContentCatalog()))
        XCTAssertEqual(defaults.data(forKey: ContentCatalogStore.key), damaged)
    }

    func testUnexpectedStoredTypeIsNotOverwritten() throws {
        let name = "ContentCatalogTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set("unexpected", forKey: ContentCatalogStore.key)
        let store = ContentCatalogStore(defaults: defaults)
        XCTAssertThrowsError(try store.save(ContentCatalog()))
        XCTAssertEqual(defaults.string(forKey: ContentCatalogStore.key), "unexpected")
    }

    func testLegacyClipboardJSONUnchangedByCatalogOperations() throws {
        let item = ClipboardItem(content: "legacy history")
        let data = try JSONEncoder().encode(item)
        let decoded = try JSONDecoder().decode(ClipboardItem.self, from: data)
        var catalog = ContentCatalog()
        catalog.assign(itemID: decoded.id, categoryID: "templates")
        XCTAssertEqual(decoded, item)
        XCTAssertEqual(decoded.content, "legacy history")
        XCTAssertEqual(catalog.category(for: decoded)?.id, "templates")
    }
}
