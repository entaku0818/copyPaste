import XCTest
@testable import ClipKit

final class ContentCatalogMeasurementTests: XCTestCase {
    @MainActor
    func testSuccessfulMutationEmitsOnlyAfterPersistingWithoutContent() throws {
        let suite = "ContentCatalogMeasurementTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let storage = ContentCatalogStore(defaults: defaults)
        var events: [FeatureMeasurementEvent] = []
        var persistedAtEmission = false
        let model = ContentCatalogViewModel(storage: storage) { event in
            events.append(event)
            persistedAtEmission = (try? storage.load().categories.contains { $0.name == "private category" }) == true
        }
        model.update(event: { .category(action: .added, level: .subcategory, outcome: $0) }) {
            $0.addCategory(name: "private category", parentID: "places", keywords: ["private tag", "https://secret.example"])
        }
        XCTAssertTrue(persistedAtEmission)
        XCTAssertEqual(events, [.category(action: .added, level: .subcategory, outcome: .success)])
        XCTAssertEqual(events[0].analyticsParameters, ["action": "added", "level": "subcategory", "outcome": "success"])
        XCTAssertFalse(String(decoding: try JSONEncoder().encode(events), as: UTF8.self).contains("private"))
    }

    @MainActor
    func testFailedSaveEmitsFailureAndKeepsCatalogAndOriginalBytes() throws {
        let suite = "ContentCatalogMeasurementTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let storage = ContentCatalogStore(defaults: defaults)
        let corrupt = Data("private invalid bytes".utf8)
        defaults.set(corrupt, forKey: ContentCatalogStore.key)
        var events: [FeatureMeasurementEvent] = []
        let model = ContentCatalogViewModel(storage: storage) { events.append($0) }
        let original = model.catalog
        model.update(event: { .classification(mode: .manual, outcome: $0) }) {
            $0.assign(itemID: UUID(), categoryID: "cafe", keywords: ["secret"])
        }
        XCTAssertEqual(model.catalog, original)
        XCTAssertEqual(defaults.data(forKey: ContentCatalogStore.key), corrupt)
        XCTAssertNotNil(model.errorMessage)
        XCTAssertEqual(events, [.classification(mode: .manual, outcome: .failure)])
    }

    @MainActor
    func testAssignmentModesEmitTheirFixedOutcomeAfterSuccessfulSave() throws {
        let suite = "ContentCatalogMeasurementTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var events: [FeatureMeasurementEvent] = []
        let model = ContentCatalogViewModel(storage: ContentCatalogStore(defaults: defaults)) { events.append($0) }
        let id = UUID()
        model.update(event: { .classification(mode: .manual, outcome: $0) }) { $0.assign(itemID: id, categoryID: "cafe", keywords: ["private keyword"]) }
        model.update(event: { .classification(mode: .automatic, outcome: $0) }) { $0.assignAutomatically(itemID: id, keywords: ["private keyword"]) }
        model.update(event: { .classification(mode: .unclassified, outcome: $0) }) { $0.assign(itemID: id, categoryID: nil) }
        XCTAssertEqual(events, [.classification(mode: .manual, outcome: .success), .classification(mode: .automatic, outcome: .success), .classification(mode: .unclassified, outcome: .success)])
        XCTAssertFalse(String(decoding: try JSONEncoder().encode(events), as: UTF8.self).contains(id.uuidString))
    }

    @MainActor
    func testAutomaticAggregateDeduplicatesRenderingAndCountsOnlyAutomaticItems() throws {
        let suite = "ContentCatalogMeasurementTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var events: [FeatureMeasurementEvent] = []
        let model = ContentCatalogViewModel(storage: ContentCatalogStore(defaults: defaults)) { events.append($0) }
        let known = ClipboardItem(url: URL(string: "https://zenn.dev/articles/private")!)
        let unknown = ClipboardItem(content: "private free text")
        let manual = ClipboardItem(content: "manual private text")
        model.catalog.assign(itemID: manual.id, categoryID: "cafe")
        model.measureAutomaticClassification(items: [])
        let items = [known, unknown, manual]
        model.measureAutomaticClassification(items: items)
        model.measureAutomaticClassification(items: items)
        model.measureAutomaticClassification(items: Array(items.reversed()))
        var favorite = known
        favorite.isFavorite = true
        model.measureAutomaticClassification(items: [favorite, unknown, manual])
        XCTAssertEqual(events, [.automaticClassification(classified: .one, unclassified: .one)])
        model.catalog.renameCategory(id: "technology", name: "private custom category")
        model.measureAutomaticClassification(items: items)
        XCTAssertEqual(events.count, 2)
        XCTAssertEqual(events.last, .automaticClassification(classified: .one, unclassified: .one))
        XCTAssertFalse(String(decoding: try JSONEncoder().encode(events), as: UTF8.self).contains("private"))
    }
}
