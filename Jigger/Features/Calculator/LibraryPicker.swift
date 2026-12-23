import SwiftUI
import JiggerCore

/// Sheet for adding a saved ingredient to the recipe.
struct LibraryPicker: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var query = ""
    /// Cancel along the bottom instead of the top (regular-width screens; see `sheetActionBar`).
    var actionBar = false
    let onPick: (String) -> Void

    var body: some View {
        NavigationStack {
            let items = store.filteredLibrary(query)
            List {
                if store.library.isEmpty {
                    EmptyStateView(systemImage: "bookmark", title: "Nothing saved yet",
                                   message: "Open any ingredient in Mix and tap Save to My Ingredients, or add one under My Ingredients.")
                        .listRowBackground(Color.clear)
                } else if items.isEmpty {
                    ContentUnavailableView.search(text: query).listRowBackground(Color.clear)
                } else {
                    ForEach(items) { item in
                        Button { onPick(item.id) } label: {
                            AdaptiveRow(alignment: .firstTextBaseline) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.name).font(Theme.name).foregroundStyle(Theme.text)
                                    Text(store.packageLabel(size: item.size, unit: item.sizeUnit))
                                        .font(Theme.detail).foregroundStyle(Theme.muted)
                                }
                                RowSpacer()
                                Text(store.money(typed: item.price)).font(Theme.figure(20, relativeTo: .title3)).foregroundStyle(Theme.text)
                            }
                            .padding(.vertical, 6)
                        }
                        .listRowBackground(Theme.surface)
                        .listRowSeparatorTint(Theme.line)
                        .accessibilityIdentifier("pick.\(item.name)")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .contentMargins(.top, 8, for: .scrollContent)
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .searchable(text: $query, prompt: "Search saved ingredients")
            .keyboardDoneBar()
            .sheetActionBar(actionBar, [SheetAction(id: "pickerCancelBar", title: "Cancel", prominent: false) { dismiss() }])
            .navigationTitle("My Ingredients")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !actionBar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { dismiss() } label: { Text("Cancel").font(Theme.body) }
                            .tint(Theme.text)
                    }
                }
            }
        }
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
    }
}
