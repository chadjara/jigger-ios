import SwiftUI
import JiggerCore
import JiggerEngine

/// Which ingredient the editor sheet is open for, and which field to focus first.
struct EditorTarget: Identifiable, Equatable {
    let id: String
    var focus: IngredientEditor.Field?
}

/// One ingredient, edited in a native grouped form: what you paid, the package, the pour and waste.
/// Changes apply as you type; the cost at the top updates live.
struct IngredientEditor: View {
    enum Field: Hashable { case name, price, size, amount, waste }

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let lineID: String
    var focusOnOpen: Field?
    @FocusState private var focus: Field?

    var body: some View {
        NavigationStack {
            Group {
                if let line = store.draft.lines.first(where: { $0.id == lineID }) {
                    form(line)
                } else {
                    // The line was removed (or the recipe changed underneath); nothing to edit.
                    Color.clear.onAppear { dismiss() }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    if focus == .amount, let line = store.draft.lines.first(where: { $0.id == lineID }) {
                        ForEach(["½", "¼", "¾"], id: \.self) { f in
                            Button(f) { addFraction(f, line) }
                                .font(.body.weight(.semibold))
                                .accessibilityLabel(spoken(f))
                                .accessibilityIdentifier("fraction.\(f)")
                        }
                        Button("/") { store.setLine(line.id, .amount, store.displayAmount(line) + "/") }
                            .font(.body.weight(.semibold))
                            .accessibilityLabel("Fraction bar")
                    }
                    Spacer()
                    Button { focus = nil } label: { Text("Done").fontWeight(.semibold) }
                        .accessibilityIdentifier("keyboardDone")
                }
            }
        }
        .tint(Theme.text)
        .pageSheet()
        .onAppear {
            guard let f = focusOnOpen else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { focus = f }
        }
    }

    // MARK: - Form

    private func form(_ line: Line) -> some View {
        let resolved = store.resolve(line)
        let item = store.libraryItem(line.libId)
        let totals = store.draftTotals
        let result = totals.line(line.id)
        let errors = result?.errors ?? [:]
        let warnings = result?.warnings ?? [:]
        let dim = dimension(of: resolved.sizeUnit) ?? .volume
        let number = (store.draft.lines.firstIndex { $0.id == line.id } ?? 0) + 1

        return Form {
            // Live cost
            Section {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Cost per drink").font(Theme.label).foregroundStyle(Theme.muted)
                    AdaptiveRow(alignment: .firstTextBaseline) {
                        PriceText(value: store.lineCostText(result), font: Theme.figure(48),
                                  color: result?.status == .ok ? Theme.text : Theme.faint, identifier: "editor.cost")
                            .flushFigure(48)
                        RowSpacer()
                        Text(store.lineShareText(result, totals: totals)).font(Theme.label).foregroundStyle(Theme.muted)
                    }
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 0, trailing: 20))
            }
            .listRowBackground(Color.clear)

            // Name
            Section {
                TextField("Ingredient name, e.g. Tito’s Vodka", text: nameBinding(line, resolved))
                    .textInputAutocapitalization(.words)
                    .submitLabel(.next)
                    .onSubmit { focus = item == nil ? .price : .amount }
                    .disabled(item != nil)
                    .foregroundStyle(item != nil ? Theme.muted : Theme.text)
                    .focused($focus, equals: .name)
                    .accessibilityLabel("Ingredient name")
                    .accessibilityIdentifier("editor.name")
                if item == nil {
                    Button { saveToLibrary(line) } label: {
                        Label("Save to My Ingredients", systemImage: "bookmark")
                    }
                    .accessibilityIdentifier("editor.saveToLibrary")
                }
            } header: {
                FormHeader("Ingredient")
            } footer: {
                if item != nil {
                    FormNote(line.priceOverride ? "From My Ingredients, with a custom price in this recipe."
                                                : "From My Ingredients. Edit its name and package there; the price flows into every recipe.")
                        .accessibilityIdentifier("editor.tag")
                }
            }
            .listRowBackground(Theme.surface)

            // Price and package
            Section {
                LabeledContent("Price paid") {
                    NumberField(text: textBinding(line, .price, resolved.price), placeholder: "0.00", prefix: store.currencySymbol,
                                plain: true, identifier: "editor.price", spokenLabel: "Price paid",
                                focus: $focus, focusValue: .price)
                }
                if let item, line.priceOverride {
                    Button("Use saved price, \(store.money(typed: item.price))") { store.revertPrice(line.id) }
                        .accessibilityIdentifier("editor.revertPrice")
                }
                packageRows(line, resolved: resolved, linked: item != nil)
            } header: {
                FormHeader("What you paid")
            } footer: {
                if errors[.price] != nil || errors[.size] != nil {
                    VStack(alignment: .leading, spacing: 6) {
                        FieldMessage(text: errors[.price], identifier: "editor.error.price")
                        FieldMessage(text: errors[.size], identifier: "editor.error.size")
                    }
                }
            }
            .listRowBackground(Theme.surface)

            // Pour
            Section {
                AdaptiveRow {
                    HStack(spacing: 10) {
                        NumberField(text: amountBinding(line), placeholder: dim == .count ? "1/2" : "0",
                                    identifier: "editor.amount", spokenLabel: "Used per drink",
                                    focus: $focus, focusValue: .amount)
                        amountUnit(line, dim: dim)
                    }
                    .fixedSize()
                    RowSpacer()
                    Stepper("Adjust pour", onIncrement: { store.stepPour(line.id, by: 1) },
                            onDecrement: { store.stepPour(line.id, by: -1) })
                        .labelsHidden()
                        .accessibilityLabel("Adjust pour by \(plainString(store.pourStep(line))) \(store.unitLabel(store.displayAmountUnit(line), pour: true))")
                        .accessibilityIdentifier("editor.stepper")
                }
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                if dim == .volume {
                    PourChips(pours: Catalog.pours(for: store.settings.displayUnit),
                              isSelected: { store.isPourSelected(line, $0) }, choose: { store.tapPour(line.id, $0) })
                }
                if let note = store.enteredAsNote(line) {
                    Text(note).font(Theme.detail).foregroundStyle(Theme.muted).accessibilityIdentifier("editor.enteredAs")
                }
            } header: {
                FormHeader("Used per drink")
            } footer: {
                if errors[.amount] != nil || warnings[.amount] != nil {
                    VStack(alignment: .leading, spacing: 6) {
                        FieldMessage(text: errors[.amount], identifier: "editor.error.amount")
                        FieldMessage(text: warnings[.amount], kind: .warning, identifier: "editor.warning.amount")
                    }
                }
            }
            .listRowBackground(Theme.surface)

            // Waste
            Section {
                LabeledContent("Waste") {
                    NumberField(text: textBinding(line, .wastePct, line.wastePct),
                                placeholder: store.draft.wastePct.isEmpty ? "0" : store.draft.wastePct, suffix: "%",
                                plain: true, identifier: "editor.waste", spokenLabel: "Waste percent for this ingredient",
                                focus: $focus, focusValue: .waste)
                }
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    FieldMessage(text: errors[.waste], identifier: "editor.error.waste")
                    FieldMessage(text: warnings[.waste], kind: .warning, identifier: "editor.warning.waste")
                    FormNote(store.draft.wastePct.isEmpty
                             ? "Spills and spoilage. Leave empty for no waste, or set one % for every ingredient on the Mix screen."
                             : "Leave empty to use the recipe’s \(store.draft.wastePct)% waste.")
                }
            }
            .listRowBackground(Theme.surface)

            Section {
                Button(role: .destructive) {
                    dismiss()
                    store.removeLine(line.id)
                } label: {
                    Label("Remove ingredient", systemImage: "trash")
                }
                .foregroundStyle(Theme.danger)
                .tint(Theme.danger)
                .accessibilityIdentifier("editor.remove")
            }
            .listRowBackground(Theme.surface)
        }
        .contentMargins(.top, 8, for: .scrollContent)   // the cost sits close under the title
        .keyboardDoneBarless()
        .navigationTitle(resolved.name.isEmpty ? "Ingredient \(number)" : resolved.name)
        // Done is a full-width button along the bottom on every device: thumb-friendly, above the keyboard,
        // and drawn by the form itself, so no presentation style can hide it (iPhone Duo's sheet dropped the
        // navigation-bar button).
        .sheetActionBar(true, [SheetAction(id: "editor.done", title: "Done") { dismiss() }])
    }

    // MARK: - Package and unit

    @ViewBuilder
    private func packageRows(_ line: Line, resolved: Line, linked: Bool) -> some View {
        if linked {
            LabeledContent("Package", value: store.packageLabel(size: resolved.size, unit: resolved.sizeUnit))
                .accessibilityIdentifier("editor.package")
        } else if line.pkgMode != "custom" {
            Picker("Package", selection: presetBinding(line)) {
                ForEach(Catalog.packagePresets) { p in Text(p.label).tag(p.id) }
                if !Catalog.isPreset(size: line.size, unit: line.sizeUnit) {
                    Text(store.packageLabel(size: line.size, unit: line.sizeUnit)).tag("current")
                }
                Text("Custom size or unit…").tag("custom")
            }
            .formPickerStyle()
            .accessibilityIdentifier("editor.package")
        } else {
            LabeledContent("Package size") {
                NumberField(text: textBinding(line, .size, line.size), placeholder: "Size", plain: true,
                            identifier: "editor.size", spokenLabel: "Package size", focus: $focus, focusValue: .size)
            }
            Picker("Unit", selection: Binding(get: { JiggerUnit(rawValue: line.sizeUnit) ?? .ml },
                                              set: { store.setSizeUnit(line.id, $0) })) {
                ForEach(Catalog.packageUnits, id: \.self) { u in Text(u.label).tag(u) }
            }
            .formPickerStyle()
            .accessibilityIdentifier("editor.sizeUnit")
            Button("Use bottle sizes") { store.usePresetPackages(line.id) }
        }
    }

    @ViewBuilder
    private func amountUnit(_ line: Line, dim: UnitDimension) -> some View {
        switch dim {
        case .volume:
            Text(store.unitLabel(store.settings.displayUnit, pour: true)).foregroundStyle(Theme.muted)
                .accessibilityIdentifier("editor.unit")
        case .count:
            Text("each").foregroundStyle(Theme.muted).accessibilityIdentifier("editor.unit")
        case .weight:
            Picker("Pour unit", selection: Binding(get: { JiggerUnit(rawValue: line.amountUnit) ?? .g },
                                                   set: { store.setAmountUnit(line.id, $0) })) {
                ForEach(Catalog.weightPourUnits, id: \.self) { u in Text(u.label).tag(u) }
            }
            .pickerStyle(.menu)
            .tint(Theme.muted)
            .labelsHidden()
            .fixedSize()
            .accessibilityIdentifier("editor.amountUnit")
        }
    }

    // MARK: - Actions and bindings

    private func saveToLibrary(_ line: Line) {
        switch store.saveLineToLibrary(line.id) {
        case .needsName: focus = .name
        case .needsPrice: focus = .price
        case .needsSize: focus = .size
        case .saved: focus = nil
        }
    }

    /// "½" after a whole number makes a mixed number ("1" → "1 1/2"); otherwise it replaces the pour.
    private func addFraction(_ symbol: String, _ line: Line) {
        let f = ["½": "1/2", "¼": "1/4", "¾": "3/4"][symbol] ?? symbol
        let current = store.displayAmount(line).trimmingCharacters(in: .whitespaces)
        let next = Int(current).map { $0 > 0 ? "\($0) \(f)" : f } ?? f
        store.setLine(line.id, .amount, next)
    }

    private func spoken(_ symbol: String) -> String {
        ["½": "One half", "¼": "One quarter", "¾": "Three quarters"][symbol] ?? symbol
    }

    private func nameBinding(_ line: Line, _ resolved: Line) -> Binding<String> {
        Binding(get: { resolved.name }, set: { store.setLine(line.id, .name, String($0.prefix(80))) })
    }

    private func textBinding(_ line: Line, _ field: LineTextField, _ current: String) -> Binding<String> {
        Binding(get: { current }, set: { store.setLine(line.id, field, store.normalizeTyped(String($0.prefix(20)))) })
    }

    /// The pour as shown in the current oz/mL setting; typing replaces it in that unit.
    private func amountBinding(_ line: Line) -> Binding<String> {
        Binding(get: { store.displayAmount(line) },
                set: { store.setLine(line.id, .amount, store.normalizePour(String($0.prefix(20)))) })
    }

    private func presetBinding(_ line: Line) -> Binding<String> {
        Binding(get: {
            Catalog.isPreset(size: line.size, unit: line.sizeUnit) ? "\(line.size)|\(line.sizeUnit)" : "current"
        }, set: { value in
            if value == "custom" {
                store.useCustomPackage(line.id)
                DispatchQueue.main.async { focus = .size }
            } else if let p = Catalog.packagePresets.first(where: { $0.id == value }) {
                store.choosePreset(line.id, p)
            }
        })
    }
}

private extension View {
    /// The editor declares its own keyboard bar (with fraction keys), so it only adds drag-to-dismiss.
    func keyboardDoneBarless() -> some View { scrollDismissesKeyboard(.interactively) }
}

/// The common pours: one row where they all fit, otherwise rows of four, so none is ever hidden.
private struct PourChips: View {
    let pours: [String]
    let isSelected: (String) -> Bool
    let choose: (String) -> Void
    private let columns = 4

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { ForEach(pours, id: \.self) { chip($0) } }
            VStack(spacing: 8) {
                ForEach(Array(stride(from: 0, to: pours.count, by: columns)), id: \.self) { start in
                    HStack(spacing: 8) {
                        ForEach(start..<(start + columns), id: \.self) { i in
                            if i < pours.count {
                                chip(pours[i], expands: true)
                            } else {
                                Color.clear.frame(maxWidth: .infinity, maxHeight: 0)
                            }
                        }
                    }
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Common pours")
    }

    private func chip(_ pour: String, expands: Bool = false) -> some View {
        Chip(title: pour, selected: isSelected(pour), expands: expands, identifier: "editor.pour.\(pour)") { choose(pour) }
    }
}
