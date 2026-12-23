import SwiftUI
import JiggerCore
import JiggerEngine

/// One waste % for the whole recipe, set once instead of on every ingredient.
/// Ingredients with their own % keep it; a one-tap action brings them all in line.
struct WasteAllRow: View {
    @Environment(AppStore.self) private var store
    var focus: FocusState<FieldFocus?>.Binding

    var body: some View {
        let draft = store.draft
        let error = store.recipeWasteError(draft)
        let own = store.linesWithOwnWaste
        let pct = draft.wastePct.trimmingCharacters(in: .whitespaces)

        VStack(alignment: .leading, spacing: 12) {
            AdaptiveRow {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Waste").font(Theme.name).foregroundStyle(Theme.text)
                    Text("Spills, overpours and spoilage. Applies to every ingredient without its own %.")
                        .font(Theme.detail)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                RowSpacer()
                NumberField(text: store.binding(.wastePct), suffix: "%", invalid: error != nil,
                            identifier: "recipeWaste", spokenLabel: "Waste percent for all ingredients",
                            focus: focus, focusValue: .recipeWaste)
                    .fixedSize()
            }
            FieldMessage(text: error, identifier: "recipeWasteError")
            if error == nil, let w = parseNumber(draft.wastePct).value, w > 50 {
                FieldMessage(text: "Over 50% waste is unusual. Check the waste %.", kind: .warning)
            }
            if own > 0 {
                AdaptiveRow {
                    Text(own == 1 ? "1 ingredient uses its own %" : "\(own) ingredients use their own %")
                        .font(Theme.detail)
                        .foregroundStyle(Theme.muted)
                    RowSpacer()
                    Button(pct.isEmpty ? "Clear their %" : "Use \(pct)% for all") {
                        focus.wrappedValue = nil
                        store.applyRecipeWasteToAll()
                    }
                    .buttonStyle(JButtonStyle(compact: true, onCard: true))
                    .disabled(error != nil)
                    .accessibilityIdentifier("applyWasteToAll")
                }
            }
        }
    }
}
