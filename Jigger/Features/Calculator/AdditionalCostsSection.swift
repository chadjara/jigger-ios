import SwiftUI
import JiggerCore
import JiggerEngine

/// Folded away by default: garnish, napkin, straw, cup and other prep.
struct AdditionalCostsSection: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let totals: RecipeTotals
    var focus: FocusState<FieldFocus?>.Binding
    @State private var expanded = false

    var body: some View {
        let draft = store.draft
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { expanded.toggle() }
            } label: {
                HStack(spacing: 12) {
                    AdaptiveRow(alignment: .firstTextBaseline) {
                        Text("Additional costs").font(Theme.name).foregroundStyle(Theme.text)
                        RowSpacer()
                        Text(store.extrasSummary(draft, totals))
                            .font(Theme.label)
                            .foregroundStyle(Theme.muted)
                            .accessibilityIdentifier("extrasSummary")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.down")
                        .font(.system(.footnote, weight: .semibold))
                        .foregroundStyle(Theme.faint)
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 18)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressedStyle())
            .accessibilityValue(expanded ? "Expanded" : "Collapsed")
            .accessibilityIdentifier("additionalCosts")

            if expanded {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Per-drink costs that aren’t ingredients. Leave a field empty if you already added that item as an ingredient above, so it isn’t counted twice.")
                        .font(Theme.detail)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 240 : 128), spacing: 12, alignment: .bottomLeading)],
                              alignment: .leading, spacing: 16) {
                        ForEach(Catalog.extras) { extra in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(extra.label).font(Theme.detail).foregroundStyle(Theme.muted).accessibilityHidden(true)
                                NumberField(text: extraBinding(extra.key), placeholder: "0.00", prefix: store.currencySymbol,
                                            invalid: totals.extrasErrors[extra.key] != nil, expands: true,
                                            identifier: "extra.\(extra.key)", spokenLabel: extra.label,
                                            focus: focus, focusValue: .extra(extra.key))
                            }
                        }
                    }
                    FieldMessage(text: totals.extrasErrors.isEmpty ? nil : "Enter amounts like 0.10 (or leave a field empty).",
                                 identifier: "extrasError")
                }
                .padding(.bottom, 20)
                .transition(.opacity)
            }
        }
    }

    private func extraBinding(_ key: String) -> Binding<String> {
        Binding(get: { store.draft.extras[key] ?? "" }, set: { store.setExtra(key, store.normalizeTyped($0)) })
    }
}
