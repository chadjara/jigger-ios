import SwiftUI
import JiggerCore
import JiggerEngine

/// What to charge: the target, the menu price, and how that price performs.
struct PricingCard: View {
    @Environment(AppStore.self) private var store
    let totals: RecipeTotals
    var focus: FocusState<FieldFocus?>.Binding

    var body: some View {
        let draft = store.draft
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Pricing")
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    AdaptiveRow {
                        label("Target beverage cost")
                        RowSpacer()
                        HStack(spacing: 12) {
                            NumberField(text: store.binding(.targetPct), placeholder: "20", suffix: "%",
                                        invalid: totals.targetError != nil, identifier: "targetPct",
                                        spokenLabel: "Target beverage cost", focus: focus, focusValue: .target)
                            Stepper("Target beverage cost", onIncrement: { stepTarget(1) }, onDecrement: { stepTarget(-1) })
                                .labelsHidden()
                                .accessibilityIdentifier("targetStepper")
                        }
                        .fixedSize()
                    }
                    FieldMessage(text: totals.targetError, identifier: "targetError")
                    FieldMessage(text: totals.targetNote, kind: .warning, identifier: "targetNote")
                }
                VStack(alignment: .leading, spacing: 8) {
                    AdaptiveRow {
                        label("Your menu price")
                        RowSpacer()
                        NumberField(text: store.binding(.menuPrice), placeholder: "0.00", prefix: store.currencySymbol,
                                    invalid: totals.menuError != nil, identifier: "menuPrice",
                                    spokenLabel: "Your menu price", focus: focus, focusValue: .menuPrice)
                            .fixedSize()
                    }
                    FieldMessage(text: totals.menuError, identifier: "menuError")
                    FieldMessage(text: totals.menuBelowCostBy.map { "Below cost: you’d lose \(store.money($0)) on every drink." },
                                 kind: .warning, identifier: "menuWarning")
                }
                Hairline()
                AdaptiveRow(alignment: .top, spacing: 8) {
                    stat("Beverage cost", formatPct(totals.bevCostPct), id: "bevCostPct")
                    stat("Gross profit", store.money(totals.grossProfit), tone: profitTone, id: "grossProfit")
                    stat("Gross margin", formatPct(totals.grossMargin), id: "grossMargin")
                }
                if let compare = store.comparisonText(draft, totals) {
                    Text(compare)
                        .font(Theme.detail)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("comparison")
                }
            }
            .card()
        }
    }

    private func label(_ text: String) -> some View {
        Text(text).font(Theme.label).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
    }

    private func stat(_ label: String, _ value: String, tone: DisplayTone = .plain, id: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(Theme.caption).foregroundStyle(Theme.muted)
            PriceText(value: value, font: Theme.figure(28, relativeTo: .title2), color: tone.color, identifier: id)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var profitTone: DisplayTone {
        guard let p = totals.grossProfit else { return .plain }
        return p < 0 ? .bad : .good
    }

    /// Target % in whole steps, kept within 1–99.
    private func stepTarget(_ delta: Int) {
        focus.wrappedValue = nil
        let current = parseNumber(store.draft.targetPct).value ?? parseNumber(store.settings.targetPct).value ?? 20
        var next = roundHalfUp(current, places: 0) + Decimal(delta)
        next = min(max(next, 1), 99)
        store.setRecipe(.targetPct, plainString(next))
    }
}

/// The same drink, by the batch.
struct BatchCard: View {
    @Environment(AppStore.self) private var store
    let totals: RecipeTotals
    var focus: FocusState<FieldFocus?>.Binding

    var body: some View {
        let draft = store.draft
        let rows = store.batchRows(totals)
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Batch")
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    ForEach(Catalog.servingChoices, id: \.self) { n in
                        Chip(title: n, selected: draft.servings.trimmingCharacters(in: .whitespaces) == n, expands: true,
                             identifier: "servings.\(n)") {
                            focus.wrappedValue = nil
                            store.setRecipe(.servings, n)
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    AdaptiveRow {
                        Text("Number of drinks").font(Theme.label).foregroundStyle(Theme.text)
                        RowSpacer()
                        HStack(spacing: 12) {
                            NumberField(text: store.binding(.servings), placeholder: "1", keyboard: .numberPad,
                                        invalid: totals.servingsError != nil, identifier: "servings",
                                        spokenLabel: "Number of drinks", focus: focus, focusValue: .servings)
                            Stepper("Number of drinks", onIncrement: { stepServings(1) }, onDecrement: { stepServings(-1) })
                                .labelsHidden()
                                .accessibilityIdentifier("servingsStepper")
                        }
                        .fixedSize()
                    }
                    FieldMessage(text: totals.servingsError, identifier: "servingsError")
                }
                if !rows.isEmpty {
                    Hairline()
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
                            KeyValueRow(label: row.label, value: row.value, tone: row.tone.display, identifier: "batch\(i)")
                        }
                    }
                }
            }
            .card()
        }
    }

    /// Servings in whole drinks, kept within 1–10,000.
    private func stepServings(_ delta: Int) {
        focus.wrappedValue = nil
        let current = parseNumber(store.draft.servings).value ?? 1
        var next = roundHalfUp(current, places: 0) + Decimal(delta)
        next = min(max(next, 1), 10_000)
        store.setRecipe(.servings, plainString(next))
    }
}

/// Print or share the cost analysis, and what the figures do and don't cover.
struct CostSheetActions: View {
    @Environment(AppStore.self) private var store
    var focus: FocusState<FieldFocus?>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AdaptiveRow {
                Button { focus.wrappedValue = nil; PDFActions.share(store.costSheet(for: store.draft), store: store) } label: {
                    Text("Share PDF")
                }
                .accessibilityIdentifier("sharePDF")
                Button { focus.wrappedValue = nil; PDFActions.print(store.costSheet(for: store.draft), store: store) } label: {
                    Text("Print")
                }
                .accessibilityIdentifier("printSheet")
            }
            .buttonStyle(JButtonStyle(expands: true))
            Text("Beverage cost is the drink’s cost as a share of its price. Gross margin is what’s left. Both count ingredients and listed additional costs only, never labor, rent, taxes or overhead.")
                .font(Theme.detail)
                .foregroundStyle(Theme.faint)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension AppStore {
    /// A recipe field as the number fields edit it: cleaned as it's typed.
    func binding(_ field: RecipeTextField) -> Binding<String> {
        Binding(get: {
            switch field {
            case .targetPct: return self.draft.targetPct
            case .menuPrice: return self.draft.menuPrice
            case .servings: return self.draft.servings
            case .wastePct: return self.draft.wastePct
            case .name: return self.draft.name
            }
        }, set: { self.setRecipe(field, self.normalizeTyped($0)) })
    }
}
