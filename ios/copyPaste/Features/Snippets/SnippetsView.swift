import SwiftUI
import ComposableArchitecture

/// 定型文（スニペット）の一覧・登録・編集・並び替え画面
struct SnippetsView: View {
    let store: StoreOf<ClipboardHistoryFeature>
    @State private var showAddSheet = false
    @State private var editingSnippet: Snippet?

    var body: some View {
        Group {
            if store.snippets.isEmpty {
                ContentUnavailableView(
                    "snippets.empty",
                    systemImage: "text.quote",
                    description: Text("snippets.emptyDescription")
                )
            } else {
                List {
                    ForEach(Array(store.snippets.enumerated()), id: \.element.id) { index, snippet in
                        SnippetListRow(
                            snippet: snippet,
                            copied: store.copiedSnippetID == snippet.id,
                            onEdit: { editingSnippet = snippet },
                            onCopy: { store.send(.copySnippet(snippet.id)) }
                        )
                        .clipKitCardRow(.at(index, count: store.snippets.count))
                    }
                    .onDelete { store.send(.deleteSnippets($0)) }
                    .onMove { store.send(.moveSnippets($0, $1)) }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(ClipKitColor.canvas)
            }
        }
        .navigationTitle("snippets.title")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                EditButton()
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    if store.canAddSnippet {
                        showAddSheet = true
                    } else {
                        store.send(.showPaywall(.snippetsAddButton))
                    }
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if !store.isProUser {
                VStack(spacing: 0) {
                    Text(String(
                        format: String(localized: "snippets.freeLimit %lld"),
                        Int64(ClipboardHistoryFeature.State.freeSnippetLimit)
                    ))
                    .font(.caption)
                    .foregroundColor(ClipKitColor.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(.regularMaterial)

                    BannerAdView()
                        .frame(height: BannerAdView.adaptiveHeight)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity)
                        .background(ClipKitColor.canvas)
                }
            }
        }
        .onAppear {
            store.send(.updateProStatus)
            store.send(.loadSnippets)
        }
        .sheet(isPresented: $showAddSheet) {
            SnippetEditorView { title, content in
                store.send(.addSnippet(title: title, content: content))
            }
        }
        .sheet(item: $editingSnippet) { snippet in
            SnippetEditorView(snippet: snippet) { title, content in
                var updated = snippet
                updated.title = title
                updated.content = content
                store.send(.updateSnippet(updated))
            }
        }
    }
}

/// Separate borderless buttons prevent a copy tap from also opening the editor in a List.
private struct SnippetListRow: View {
    let snippet: Snippet
    let copied: Bool
    let onEdit: () -> Void
    let onCopy: () -> Void
    @Environment(\.editMode) private var editMode
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: ClipKitSpacing.rowGap) {
            Button(action: onEdit) {
                HStack(spacing: ClipKitSpacing.rowGap) {
                    IconBadge(systemImage: "text.quote", colors: ClipKitColor.badgeIndigo, size: 40)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(snippet.displayTitle)
                            .font(ClipKitFont.rowTitleEmphasized)
                            .foregroundColor(ClipKitColor.textPrimary)
                            .lineLimit(1)
                        Text(snippet.content)
                            .font(ClipKitFont.meta)
                            .foregroundColor(ClipKitColor.textTertiary)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("snippet.edit.\(snippet.id)")
            .accessibilityHint(Text("snippets.edit.hint"))

            Button(action: onCopy) {
                Group {
                    if dynamicTypeSize.isAccessibilitySize {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    } else {
                        Label(copied ? String(localized: "copy.done") : String(localized: "copy.action"),
                              systemImage: copied ? "checkmark" : "doc.on.doc")
                            .lineLimit(1)
                    }
                }
                .font(.callout)
                .foregroundStyle(copied ? ClipKitColor.success : ClipKitColor.indigo)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .tint(copied ? ClipKitColor.success : ClipKitColor.indigo)
            .disabled(editMode?.wrappedValue.isEditing == true ||
                      snippet.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityLabel(String(format: String(localized: "snippets.copy.label %@"), snippet.displayTitle))
            .accessibilityValue(copied ? String(localized: "copy.done") : "")
            .accessibilityHint(Text("snippets.copy.hint"))
            .accessibilityIdentifier("snippet.copy.\(snippet.id)")
            .onChange(of: copied) { _, didCopy in
                if didCopy {
                    UIAccessibility.post(notification: .announcement, argument: String(localized: "copy.done"))
                }
            }
        }
    }
}

/// スニペットの新規登録・編集シート
struct SnippetEditorView: View {
    var snippet: Snippet?
    let onSave: (String, String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var content: String

    init(snippet: Snippet? = nil, onSave: @escaping (String, String) -> Void) {
        self.snippet = snippet
        self.onSave = onSave
        _title = State(initialValue: snippet?.title ?? "")
        _content = State(initialValue: snippet?.content ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("snippets.titleField") {
                    TextField("snippets.titlePlaceholder", text: $title)
                }
                Section {
                    TextEditor(text: $content)
                        .frame(minHeight: 120)
                } header: {
                    Text("snippets.contentField")
                } footer: {
                    Text("snippets.placeholderHint")
                }
            }
            .navigationTitle(snippet == nil ? Text("snippets.add") : Text("snippets.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("snippets.cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("snippets.save") {
                        onSave(title, content)
                        dismiss()
                    }
                    .disabled(content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
