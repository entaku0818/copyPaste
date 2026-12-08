import Foundation

/// Content meaning is independent of the existing URL/image/text format filter.
struct ContentCategory: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var parentID: String?
    var keywords: [String]

    /// Translate untouched built-ins at display time. Custom names remain user-owned data.
    /// Persistence and matching keep the original stable category IDs and canonical names.
    var displayName: String { localizedDisplayName() }

    func localizedDisplayName(bundle: Bundle = .main) -> String {
        switch (id, name) {
        case ("places", "お店・場所"): return String(localized: "catalog.category.places", defaultValue: "Shops and places", table: "ContentCatalog", bundle: bundle)
        case ("cafe", "カフェ"): return String(localized: "catalog.category.cafe", defaultValue: "Cafés", table: "ContentCatalog", bundle: bundle)
        case ("restaurant", "レストラン"): return String(localized: "catalog.category.restaurant", defaultValue: "Restaurants", table: "ContentCatalog", bundle: bundle)
        case ("products", "商品"): return String(localized: "catalog.category.products", defaultValue: "Products", table: "ContentCatalog", bundle: bundle)
        case ("appliances", "家電"): return String(localized: "catalog.category.appliances", defaultValue: "Appliances", table: "ContentCatalog", bundle: bundle)
        case ("articles", "記事・資料"): return String(localized: "catalog.category.articles", defaultValue: "Articles and resources", table: "ContentCatalog", bundle: bundle)
        case ("technology", "技術記事"): return String(localized: "catalog.category.technology", defaultValue: "Technology articles", table: "ContentCatalog", bundle: bundle)
        case ("works", "作品・イベント"): return String(localized: "catalog.category.works", defaultValue: "Works and events", table: "ContentCatalog", bundle: bundle)
        case ("movies", "映画"): return String(localized: "catalog.category.movies", defaultValue: "Movies", table: "ContentCatalog", bundle: bundle)
        case ("templates", "定型情報"): return String(localized: "catalog.category.templates", defaultValue: "Reusable information", table: "ContentCatalog", bundle: bundle)
        case ("contact", "連絡先"): return String(localized: "catalog.category.contact", defaultValue: "Contacts", table: "ContentCatalog", bundle: bundle)
        default: return name
        }
    }

    /// Opening and saving an unchanged translated built-in must not rename it.
    func nameAfterEditing(_ editedName: String, bundle: Bundle = .main) -> String {
        editedName == localizedDisplayName(bundle: bundle) ? name : editedName
    }

}

struct ContentAssignment: Codable, Equatable {
    /// nil explicitly keeps an item unclassified rather than reclassifying it automatically.
    var categoryID: String?
    var keywords: [String]
    var usesAutomaticCategory: Bool? = nil
}

/// Local, additive metadata: never rewrites clipboard records or their CloudKit schema.
struct ContentCatalog: Codable, Equatable {
    var categories: [ContentCategory] = Self.initialCategories
    var assignments: [String: ContentAssignment] = [:]

    static var initialCategories: [ContentCategory] {
        [
            .init(id: "places", name: "お店・場所", keywords: ["お店", "場所", "店", "restaurant", "place", "maps.google", "tabelog"]),
            .init(id: "cafe", name: "カフェ", parentID: "places", keywords: ["カフェ", "cafe", "coffee"]),
            .init(id: "restaurant", name: "レストラン", parentID: "places", keywords: ["レストラン", "restaurant"]),
            .init(id: "products", name: "商品", keywords: ["商品", "product", "amazon.co.jp", "amazon.com", "rakuten.co.jp"]),
            .init(id: "appliances", name: "家電", parentID: "products", keywords: ["家電", "appliance"]),
            .init(id: "articles", name: "記事・資料", keywords: ["記事", "資料", "article", "document"]),
            .init(id: "technology", name: "技術記事", parentID: "articles", keywords: ["技術記事", "qiita.com", "zenn.dev", "developer.apple.com"]),
            .init(id: "works", name: "作品・イベント", keywords: ["作品", "イベント", "event"]),
            .init(id: "movies", name: "映画", parentID: "works", keywords: ["映画", "movie", "cinema"]),
            .init(id: "templates", name: "定型情報", keywords: ["定型情報", "template"]),
            .init(id: "contact", name: "連絡先", parentID: "templates", keywords: ["連絡先", "contact"])
        ]
    }

    func assignment(for id: UUID) -> ContentAssignment? { assignments[id.uuidString] }

    func category(for item: ClipboardItem) -> ContentCategory? {
        if let assignment = assignment(for: item.id), assignment.usesAutomaticCategory != true {
            return categories.first { $0.id == assignment.categoryID }
        }
        let content = Self.normalize([item.textContent, item.url?.absoluteString, item.ocrText, item.fileName].compactMap { $0 }.joined(separator: " "))
        // Prefer a specific subcategory. Only explicit lexical evidence is used.
        return categories.filter { $0.parentID != nil }.first { matches($0, in: content) }
            ?? categories.filter { $0.parentID == nil }.first { matches($0, in: content) }
    }

    mutating func assign(itemID: UUID, categoryID: String?, keywords: [String] = []) {
        let validID = categories.contains { $0.id == categoryID } ? categoryID : nil
        assignments[itemID.uuidString] = .init(categoryID: validID, keywords: Self.cleaned(keywords))
    }

    mutating func assignAutomatically(itemID: UUID, keywords: [String] = []) {
        assignments[itemID.uuidString] = .init(categoryID: nil, keywords: Self.cleaned(keywords), usesAutomaticCategory: true)
    }

    @discardableResult
    mutating func addCategory(name: String, parentID: String? = nil, keywords: [String] = []) -> String {
        let id = UUID().uuidString
        let parent = categories.first { $0.id == parentID && $0.parentID == nil }?.id
        categories.append(.init(id: id, name: name.trimmingCharacters(in: .whitespacesAndNewlines), parentID: parent, keywords: Self.cleaned(keywords)))
        return id
    }

    mutating func renameCategory(id: String, name: String, keywords: [String]? = nil) {
        guard let index = categories.firstIndex(where: { $0.id == id }), !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        categories[index].name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let keywords { categories[index].keywords = Self.cleaned(keywords) }
    }

    mutating func moveCategory(id: String, to destination: Int) {
        guard let index = categories.firstIndex(where: { $0.id == id }) else { return }
        let category = categories.remove(at: index)
        categories.insert(category, at: min(max(0, destination), categories.count))
    }

    mutating func deleteCategory(id: String) {
        let removed = Set(categories.filter { $0.id == id || $0.parentID == id }.map(\.id))
        categories.removeAll { removed.contains($0.id) }
        for key in Array(assignments.keys) {
            if let categoryID = assignments[key]?.categoryID, removed.contains(categoryID) {
                assignments[key]?.categoryID = nil
            }
        }
    }

    func relatedItems(context: String?, items: [ClipboardItem], limit: Int = 10) -> [ClipboardItem] {
        guard let context else { return [] }
        // Proxies expose host-dependent fragments. Bound work; never persist input text.
        let query = Self.normalize(String(context.suffix(160)))
        guard !query.isEmpty else { return [] }
        let tokens = query.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { $0.count >= 2 }
        return items.filter { ($0.type == .url || $0.type == .image) && $0.deletedAt == nil }
            .compactMap { item -> (ClipboardItem, Int)? in
                var score = 0
                let assigned = assignment(for: item.id)
                if let category = category(for: item) {
                    let lineage = [category] + categories.filter { $0.id == category.parentID }
                    for entry in lineage {
                        if ([entry.name, entry.displayName] + entry.keywords).contains(where: { Self.query(query, contains: $0) }) { score += 4 }
                    }
                }
                if let assigned, assigned.keywords.contains(where: { Self.query(query, contains: $0) }) { score += 8 }
                let text = Self.normalize([item.textContent, item.url?.absoluteString, item.ocrText].compactMap { $0 }.joined(separator: " "))
                if tokens.contains(where: { text.contains($0) }) { score += 1 }
                return score > 0 ? (item, score) : nil
            }
            .sorted { lhs, rhs in
                if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
                if lhs.0.timestamp != rhs.0.timestamp { return lhs.0.timestamp > rhs.0.timestamp }
                return lhs.0.id.uuidString < rhs.0.id.uuidString
            }
            .prefix(max(0, limit)).map { $0.0 }
    }

    private func matches(_ category: ContentCategory, in text: String) -> Bool {
        ([category.name, category.displayName] + category.keywords).contains { Self.query(text, contains: $0) }
    }

    private static func normalize(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    private static func query(_ text: String, contains keyword: String) -> Bool {
        let keyword = normalize(keyword.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !keyword.isEmpty else { return false }
        return text.contains(keyword)
    }

    private static func cleaned(_ keywords: [String]) -> [String] {
        var seen = Set<String>()
        return keywords.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty && seen.insert(normalize($0)).inserted }
    }
}

struct ContentCatalogStore {
    static let key = "contentCatalog.v1"
    var defaults: UserDefaults? = SharedConstants.sharedDefaults

    enum StoreError: Error { case unavailable, unsupportedVersion, invalidData }
    private struct Envelope: Codable {
        var version: Int
        var catalog: ContentCatalog
    }

    func load() throws -> ContentCatalog {
        guard let defaults else { throw StoreError.unavailable }
        guard defaults.object(forKey: Self.key) != nil else { return ContentCatalog() }
        guard let data = defaults.data(forKey: Self.key) else { throw StoreError.invalidData }
        let envelope = try JSONDecoder().decode(Envelope.self, from: data)
        guard envelope.version == 1 else { throw StoreError.unsupportedVersion }
        return envelope.catalog
    }

    func save(_ catalog: ContentCatalog) throws {
        guard let defaults else { throw StoreError.unavailable }
        // Refuse to overwrite unreadable/newer metadata; callers surface the error.
        _ = try load()
        let data = try JSONEncoder().encode(Envelope(version: 1, catalog: catalog))
        defaults.set(data, forKey: Self.key)
    }
}
