import SwiftUI

struct BackTapGuideView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: ClipKitSpacing.sectionGap) {
                    CardGroup {
                        step(
                            icon: "square.on.square",
                            title: "Create a shortcut",
                            detail: "In Shortcuts, add Get Clipboard, then add Save to ClipKit. Set the Text or link field to the Clipboard output."
                        )
                        CardDivider()
                        step(
                            icon: "hand.tap",
                            title: "Assign it to Back Tap",
                            detail: "In iPhone Settings, go to Accessibility → Touch → Back Tap → Double Tap, then select your shortcut."
                        )
                        CardDivider()
                        step(
                            icon: "tray.and.arrow.down",
                            title: "Copy and save",
                            detail: "Copy text or a web link in another app, then double-tap the back of your iPhone to save it to ClipKit history."
                        )
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("iOS may ask for permission when Shortcuts reads the clipboard.", tableName: "BackTapGuide")
                        Text("You can also save text and web links from supported apps by configuring a share sheet shortcut that passes Shortcut Input to Save to ClipKit.", tableName: "BackTapGuide")
                    }
                    .font(.footnote)
                    .foregroundStyle(ClipKitColor.textSecondary)

                    if let editorURL = URL(string: "shortcuts://create-shortcut") {
                        Link(destination: editorURL) {
                            Text("Create Shortcut", tableName: "BackTapGuide")
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(ClipKitColor.indigo)
                    }
                }
                .padding(ClipKitSpacing.screenPadding)
            }
            .background(ClipKitColor.canvas)
            .navigationTitle(Text("Set Up Back Tap", tableName: "BackTapGuide"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("button.close") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func step(icon: String, title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 12) {
            IconBadge(systemImage: icon, colors: ClipKitColor.badgeIndigo, size: 29)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title, tableName: "BackTapGuide")
                    .font(.headline)
                    .foregroundStyle(ClipKitColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(detail, tableName: "BackTapGuide")
                    .font(.subheadline)
                    .foregroundStyle(ClipKitColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(ClipKitSpacing.cardPadding)
    }
}

#Preview {
    BackTapGuideView()
}
