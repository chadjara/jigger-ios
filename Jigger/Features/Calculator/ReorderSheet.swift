import SwiftUI
import JiggerCore

/// Drag the ingredients into order: the standard iOS reorder list, always in edit mode.
struct ReorderSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Done along the bottom instead of the top (regular-width screens; see `sheetActionBar`).
    var actionBar = false

    var body: some View {
        NavigationStack {
            let totals = store.draftTotals
            List {
                Section {
                    ForEach(Array(store.draft.lines.enumerated()), id: \.element.id) { index, line in
                        AdaptiveRow(alignment: .firstTextBaseline) {
                            Text(displayName(line)).font(Theme.name).foregroundStyle(Theme.text)
                            RowSpacer()
                            Text(store.lineCostText(totals.line(line.id)))
                                .font(Theme.label)
                                .monospacedDigit()
                                .foregroundStyle(Theme.muted)
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(Theme.surface)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("reorder.\(index)")
                    }
                    .onMove { store.moveLines(fromOffsets: $0, toOffset: $1) }
                } footer: {
                    FormNote("Drag the handles to set the order the drink is built in.")
                }
            }
            .environment(\.editMode, .constant(.active))
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .sheetActionBar(actionBar, [SheetAction(id: "reorderDoneBar", title: "Done") { dismiss() }])
            .navigationTitle("Reorder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !actionBar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { dismiss() } label: { Text("Done").font(Theme.button) }
                            .accessibilityIdentifier("reorderDone")
                    }
                }
            }
        }
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
    }

    private func displayName(_ line: Line) -> String {
        let name = store.resolve(line).name
        return name.isEmpty ? "Unnamed ingredient" : name
    }
}
