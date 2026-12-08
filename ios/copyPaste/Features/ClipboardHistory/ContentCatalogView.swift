import SwiftUI

/// The catalog is device-local; clipboard payloads remain in the existing history store.
@MainActor
final class ContentCatalogViewModel: ObservableObject {
    @Published var catalog: ContentCatalog
    @Published var errorMessage: String?
    private let storage: ContentCatalogStore
    private let track: (FeatureMeasurementEvent) -> Void
    private var catalogLoaded = true
    private struct AutomaticItem: Equatable {
        var id: UUID
        var categoryID: String?
    }
    private struct AutomaticSnapshot: Equatable {
        var categories: [ContentCategory]
        var items: [AutomaticItem]
    }
    private var lastAutomaticSnapshot: AutomaticSnapshot?

    init(storage: ContentCatalogStore = ContentCatalogStore(),
         track: @escaping (FeatureMeasurementEvent) -> Void = {
             FeatureMeasurementAnalytics.live.recordApp($0)
         }) {
        self.storage = storage
        self.track = track
        do { catalog = try storage.load() }
        catch {
            catalogLoaded = false
            catalog = ContentCatalog()
            errorMessage = String(localized: "catalog.load_error", defaultValue: "保存した分類を読み込めません。既存データを保護するため保存は行いません。")
        }
    }

    func update(event: (FeatureMeasurementEvent.Outcome) -> FeatureMeasurementEvent,
                _ change: (inout ContentCatalog) -> Void) {
        var updated = catalog
        change(&updated)
        do {
            try storage.save(updated)
            catalog = updated
            catalogLoaded = true
            errorMessage = nil
            track(event(.success))
        } catch {
            track(event(.failure))
            errorMessage = String(localized: "catalog.save_error", defaultValue: "分類を保存できませんでした。もう一度お試しください。")
        }
    }

    /// Called by lifecycle/data changes, never by body or row classification rendering.
    /// The deduplication snapshot stays local; the event contains only count buckets.
    func measureAutomaticClassification(items: [ClipboardItem]) {
        guard catalogLoaded, !items.isEmpty else { return }
        let automaticItems = items.filter {
            guard let assignment = catalog.assignment(for: $0.id) else { return true }
            return assignment.usesAutomaticCategory == true
        }.map { AutomaticItem(id: $0.id, categoryID: catalog.category(for: $0)?.id) }
            .sorted { $0.id.uuidString < $1.id.uuidString }
        let snapshot = AutomaticSnapshot(categories: catalog.categories, items: automaticItems)
        guard snapshot != lastAutomaticSnapshot else { return }
        lastAutomaticSnapshot = snapshot
        let classified = automaticItems.filter { $0.categoryID != nil }.count
        track(.automaticClassification(classified: .init(count: classified),
                                       unclassified: .init(count: automaticItems.count - classified)))
    }
}

struct ContentCatalogView: View {
    @ObservedObject var model: ContentCatalogViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var editing: ContentCategory?
    @State private var adding = false
    @State private var parentID: String?
    @State private var pendingDeletion: ContentCategory?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(model.catalog.categories.filter { $0.parentID == nil }) { category in
                        categoryRow(category)
                        ForEach(model.catalog.categories.filter { $0.parentID == category.id }) { child in
                            categoryRow(child).padding(.leading, 20)
                        }
                        Button {
                            parentID = category.id
                            adding = true
                        } label: {
                            Label(String(localized: "catalog.add_subcategory", defaultValue: "サブカテゴリを追加"), systemImage: "plus")
                        }
                        .padding(.leading, 20)
                    }
                } footer: {
                    Text(String(localized: "catalog.local_scope", defaultValue: "分類とキーワードはこの端末に保存され、同じ端末のキーボードで使えます。端末間では同期されません。カテゴリを削除しても保存内容は残ります。手動で割り当てた対象は未分類になり、自動分類は残ったカテゴリで再判定します。"))
                }
            }
            .navigationTitle(String(localized: "catalog.title", defaultValue: "内容カテゴリ"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("button.close") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        parentID = nil
                        adding = true
                    } label: { Image(systemName: "plus") }
                    .accessibilityLabel(String(localized: "catalog.add", defaultValue: "カテゴリを追加"))
                }
            }
            .sheet(item: $editing) { category in
                ContentCategoryEditor(model: model, category: category, parentID: category.parentID)
            }
            .sheet(isPresented: $adding) { ContentCategoryEditor(model: model, category: nil, parentID: parentID) }
            .confirmationDialog(String(localized: "catalog.delete_confirm", defaultValue: "カテゴリを削除しますか？保存内容は削除されません。"), isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } })) {
                Button(String(localized: "item.delete"), role: .destructive) {
                    if let category = pendingDeletion { model.update(event: { .category(action: .deleted, level: category.parentID == nil ? .root : .subcategory, outcome: $0) }) { $0.deleteCategory(id: category.id) } }
                    pendingDeletion = nil
                }
            }
            .catalogError(model)
        }
    }

    private func categoryRow(_ category: ContentCategory) -> some View {
        HStack {
            Button { editing = category } label: {
                VStack(alignment: .leading) {
                    Text(category.name).foregroundStyle(.primary)
                    if !category.keywords.isEmpty { Text(category.keywords.joined(separator: ", ")).font(.caption).foregroundStyle(.secondary) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }.buttonStyle(.plain)
            .accessibilityIdentifier("catalog.category.\(category.id)")
            Menu {
                Button(String(localized: "catalog.rename", defaultValue: "名前・キーワードを編集")) { editing = category }
                Button(String(localized: "catalog.move_up", defaultValue: "上に移動")) { move(category, offset: -1) }
                Button(String(localized: "catalog.move_down", defaultValue: "下に移動")) { move(category, offset: 1) }
                Button(String(localized: "item.delete"), role: .destructive) { pendingDeletion = category }
            } label: { Image(systemName: "ellipsis.circle").frame(width: 44, height: 44) }
            .accessibilityLabel(category.name)
            .accessibilityIdentifier("catalog.menu.\(category.id)")
        }
    }

    private func move(_ category: ContentCategory, offset: Int) {
        let siblings = model.catalog.categories.filter { $0.parentID == category.parentID }
        guard let index = siblings.firstIndex(where: { $0.id == category.id }), siblings.indices.contains(index + offset),
              let destination = model.catalog.categories.firstIndex(where: { $0.id == siblings[index + offset].id }) else { return }
        model.update(event: { .category(action: .reordered, level: category.parentID == nil ? .root : .subcategory, outcome: $0) }) { $0.moveCategory(id: category.id, to: destination) }
    }
}

private struct ContentCategoryEditor: View {
    @ObservedObject var model: ContentCatalogViewModel
    let category: ContentCategory?
    let parentID: String?
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var keywords = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField(String(localized: "catalog.name", defaultValue: "名前"), text: $name).accessibilityIdentifier("catalog.name")
                Section {
                    TextField(String(localized: "catalog.keywords", defaultValue: "キーワード（カンマ区切り）"), text: $keywords, axis: .vertical).accessibilityIdentifier("catalog.keywords")
                } footer: { Text(String(localized: "catalog.keyword_help", defaultValue: "内容の自動分類と、入力に関連する候補の照合に使います。")) }
            }
            .navigationTitle(String(localized: "catalog.edit", defaultValue: "カテゴリを編集"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("button.close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "catalog.save", defaultValue: "保存")) {
                        model.update(event: { .category(action: category == nil ? .added : .edited, level: parentID == nil ? .root : .subcategory, outcome: $0) }) {
                            if let category { $0.renameCategory(id: category.id, name: name, keywords: catalogKeywords(keywords)) }
                            else { $0.addCategory(name: name, parentID: parentID, keywords: catalogKeywords(keywords)) }
                        }
                        if model.errorMessage == nil { dismiss() }
                    }.accessibilityIdentifier("catalog.save").disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear { name = category?.name ?? ""; keywords = category?.keywords.joined(separator: ", ") ?? "" }
            .catalogError(model)
        }
    }
}

struct ContentAssignmentView: View {
    @ObservedObject var model: ContentCatalogViewModel
    let item: ClipboardItem
    @Environment(\.dismiss) private var dismiss
    @State private var selectedID = "automatic"
    @State private var keywords = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(String(localized: "catalog.title", defaultValue: "内容カテゴリ"), selection: $selectedID) {
                        Text(String(localized: "catalog.automatic", defaultValue: "自動分類")).tag("automatic")
                        Text(String(localized: "catalog.unclassified", defaultValue: "未分類")).tag("unclassified")
                        ForEach(model.catalog.categories) { category in
                            Text(category.parentID == nil ? category.name : "  \(category.name)").tag(category.id)
                        }
                    }
                    LabeledContent(String(localized: "catalog.current", defaultValue: "現在の分類"), value: model.catalog.category(for: item)?.name ?? String(localized: "catalog.unclassified", defaultValue: "未分類"))
                }
                Section {
                    TextField(String(localized: "catalog.keywords", defaultValue: "キーワード（カンマ区切り）"), text: $keywords, axis: .vertical).accessibilityIdentifier("catalog.keywords")
                } footer: {
                    Text(String(localized: "catalog.item_keywords_help", defaultValue: "入力関連候補に使う、この保存内容専用のキーワードです。端末間では同期されません。"))
                }
            }
            .navigationTitle(String(localized: "catalog.classify", defaultValue: "分類・キーワード"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("button.close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "catalog.save", defaultValue: "保存")) {
                        model.update(event: { .classification(mode: selectedID == "automatic" ? .automatic : selectedID == "unclassified" ? .unclassified : .manual, outcome: $0) }) {
                            if selectedID == "automatic" {
                                $0.assignAutomatically(itemID: item.id, keywords: catalogKeywords(keywords))
                            } else {
                                $0.assign(itemID: item.id, categoryID: selectedID == "unclassified" ? nil : selectedID, keywords: catalogKeywords(keywords))
                            }
                        }
                        if model.errorMessage == nil { dismiss() }
                    }
                }
            }
            .onAppear {
                if let assignment = model.catalog.assignment(for: item.id) { selectedID = assignment.usesAutomaticCategory == true ? "automatic" : assignment.categoryID ?? "unclassified"; keywords = assignment.keywords.joined(separator: ", ") }
            }
            .catalogError(model)
        }
    }
}

private func catalogKeywords(_ value: String) -> [String] {
    value.components(separatedBy: CharacterSet(charactersIn: ",、，\n")).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
}

private extension View {
    func catalogError(_ model: ContentCatalogViewModel) -> some View {
        alert(String(localized: "catalog.error", defaultValue: "分類を保存できません"), isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
            Button("OK") { model.errorMessage = nil }
        } message: { Text(model.errorMessage ?? "") }
    }
}
