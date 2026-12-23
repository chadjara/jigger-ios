import SwiftUI
import JiggerCore
import JiggerEngine

/// My Ingredients: bottles bought often. A price changed here flows into every recipe using it,
/// except recipes with their own custom price for that line.
struct LibraryView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var query = ""
    @State private var editing: LibraryEditorTarget?

    var body: some View {
        let items = store.filteredLibrary(query)
        List {
            if store.library.isEmpty {
                EmptyStateView(systemImage: "bookmark", title: "Nothing saved yet",
                               message: "Save the bottles and produce you buy often. Change a price here and every recipe using it recalculates.",
                               actionTitle: "Add an ingredient") { editing = .new }
                    .listRowBackground(Color.clear)
            } else if items.isEmpty {
                ContentUnavailableView.search(text: query).listRowBackground(Color.clear)
            } else {
                ForEach(items) { item in
                    LibraryRow(item: item) { editing = .item(item.id) }
                        .listRowBackground(Theme.surface)
                        .listRowSeparatorTint(Theme.line)
                        .swipeActions {
                            Button(role: .destructive) { store.deleteLibraryItem(item.id) } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                }
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, 16, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .background(Theme.bg.ignoresSafeArea())
        .searchable(text: $query, prompt: "Search ingredients")
        .navigationTitle("My Ingredients")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                PDFExportMenu(identifier: "ingredientsPDF", disabled: store.library.isEmpty) { store.ingredientPriceList() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { editing = .new } label: { Image(systemName: "plus") }
                    .tint(Theme.text)
                    .accessibilityLabel("Add ingredient")
                    .accessibilityIdentifier("libAdd")
            }
        }
        .sheet(item: $editing) { target in
            LibraryItemEditor(target: target, actionBar: sizeClass == .regular)
        }
    }
}

/// A saved ingredient at a glance: name, package and price, cost per pour unit, and where it's used.
private struct LibraryRow: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize
    let item: JiggerCore.LibraryItem // qualified: SwiftUI also exports a LibraryItem
    let open: () -> Void

    var body: some View {
        let used = store.usageCount(item.id)
        let bad = !store.invalidFields(item).isEmpty
        let unit = unitCost(price: item.price, size: item.size, sizeUnit: item.sizeUnit, volumeDisplayUnit: store.settings.displayUnit)
        AdaptiveRow {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name.isEmpty ? "Unnamed ingredient" : item.name)
                    .font(Theme.name)
                    .foregroundStyle(Theme.text)
                Text("\(store.packageLabel(size: item.size, unit: item.sizeUnit)) · \(store.money(typed: item.price))")
                    .font(Theme.detail)
                    .foregroundStyle(bad ? Theme.danger : Theme.muted)
                Text(used > 0 ? "In \(used) recipe\(used == 1 ? "" : "s")" : "Not in a recipe")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.faint)
                    .accessibilityIdentifier("lib.\(item.name).used")
            }
            RowSpacer()
            if let unit {
                VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 0) {
                    Text(store.money(unit.amount)).font(Theme.figure(23, relativeTo: .title3)).foregroundStyle(Theme.text)
                    Text("per \(unit.basis.label)").font(Theme.caption).foregroundStyle(Theme.faint)
                }
                .layoutPriority(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .onTapGesture(perform: open)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: "Edit", open)
        .accessibilityIdentifier("lib.\(item.name)")
    }
}

enum LibraryEditorTarget: Identifiable, Hashable {
    case new
    case item(String)

    var id: String {
        switch self {
        case .new: return "new"
        case let .item(id): return id
        }
    }
}

/// Add or edit a saved ingredient in a native form. Edits to an existing item apply as you type;
/// a new item is added with Save once its details are valid.
struct LibraryItemEditor: View {
    enum Field: Hashable { case name, price, size }

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    let target: LibraryEditorTarget
    /// Save/Cancel or Done along the bottom instead of the top (regular-width screens; see `sheetActionBar`).
    var actionBar = false
    @State private var name = ""
    @State private var price = ""
    @State private var size = "750"
    @State private var unit: JiggerUnit = .ml
    @FocusState private var focus: Field?

    private var existingID: String? {
        if case let .item(id) = target { return id }
        return nil
    }

    var body: some View {
        let messages = store.libraryFieldMessages(name: name, price: price, size: size, sizeUnit: unit.rawValue, excluding: existingID)
        NavigationStack {
            Form {
                Section {
                    TextField("Ingredient name, e.g. Tito’s Vodka", text: $name)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.next)
                        .onSubmit { focus = .price }
                        .focused($focus, equals: .name)
                        .accessibilityLabel("Ingredient name")
                        .accessibilityIdentifier("libEditor.name")
                } header: {
                    FormHeader("Ingredient")
                } footer: {
                    FieldMessage(text: shown(messages[.name]), identifier: "libEditor.error.name")
                }
                .listRowBackground(Theme.surface)

                Section {
                    LabeledContent("Price paid") {
                        NumberField(text: numeric($price), placeholder: "0.00", prefix: store.currencySymbol, plain: true,
                                    identifier: "libEditor.price", spokenLabel: "Price paid", focus: $focus, focusValue: .price)
                    }
                    LabeledContent("Package size") {
                        NumberField(text: numeric($size), placeholder: "750", plain: true,
                                    identifier: "libEditor.size", spokenLabel: "Package size", focus: $focus, focusValue: .size)
                    }
                    Picker("Unit", selection: $unit) {
                        ForEach(Catalog.packageUnits, id: \.self) { u in Text(u.label).tag(u) }
                    }
                    .formPickerStyle()
                    .accessibilityIdentifier("libEditor.unit")
                } header: {
                    FormHeader("What you paid")
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        FieldMessage(text: shown(messages[.price]), identifier: "libEditor.error.price")
                        FieldMessage(text: shown(messages[.size]), identifier: "libEditor.error.size")
                        if let id = existingID {
                            let used = store.usageCount(id)
                            FormNote(used > 0 ? "Used in \(used) saved recipe\(used == 1 ? "" : "s"). A new price updates them, except recipes with their own custom price."
                                              : "Not in a saved recipe yet.")
                        }
                    }
                }
                .listRowBackground(Theme.surface)

                if let id = existingID {
                    Section {
                        Button(role: .destructive) {
                            dismiss()
                            store.deleteLibraryItem(id)
                        } label: { Label("Delete ingredient", systemImage: "trash") }
                            .foregroundStyle(Theme.danger)
                            .tint(Theme.danger)
                            .accessibilityIdentifier("libEditor.delete")
                    }
                    .listRowBackground(Theme.surface)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .scrollDismissesKeyboard(.interactively)
            .sheetActionBar(actionBar, existingID == nil
                ? [SheetAction(id: "libEditor.cancelBar", title: "Cancel", prominent: false) { dismiss() },
                   SheetAction(id: "libEditor.saveBar", title: "Save", enabled: messages.isEmpty) { save() }]
                : [SheetAction(id: "libEditor.doneBar", title: "Done") { dismiss() }])
            .navigationTitle(existingID == nil ? "New ingredient" : (name.isEmpty ? "Ingredient" : name))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !actionBar && existingID == nil {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Cancel") { dismiss() }.tint(Theme.text).accessibilityIdentifier("libEditor.cancel")
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { save() } label: { Text("Save").font(Theme.button) }
                            .disabled(!messages.isEmpty)
                            .accessibilityIdentifier("libEditor.save")
                    }
                } else if !actionBar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { dismiss() } label: { Text("Done").font(Theme.button) }
                            .accessibilityIdentifier("libEditor.done")
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button { focus = nil } label: { Text("Done").fontWeight(.semibold) }
                        .accessibilityIdentifier("keyboardDone")
                }
            }
            .onAppear(perform: load)
            .onChange(of: name) { apply(.name, name) }
            .onChange(of: price) { apply(.price, price) }
            .onChange(of: size) { apply(.size, size) }
            .onChange(of: unit) { if let id = existingID { store.setLibrarySizeUnit(id, unit) } }
        }
        .tint(Theme.brass)
        .pageSheet(typeSize.isAccessibilitySize)
    }

    /// New items stay quiet until something has been typed; existing items always show what's wrong.
    private func shown(_ message: String?) -> String? {
        guard existingID == nil else { return message }
        return name.isEmpty && price.isEmpty ? nil : message
    }

    private func load() {
        if let id = existingID, let item = store.libraryItem(id) {
            name = item.name
            price = item.price
            size = item.size
            unit = JiggerUnit(rawValue: item.sizeUnit) ?? .ml
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { focus = .name }
        }
    }

    private func apply(_ field: LibraryTextField, _ value: String) {
        guard let id = existingID, let item = store.libraryItem(id) else { return }
        let current: String
        switch field {
        case .name: current = item.name
        case .price: current = item.price
        case .size: current = item.size
        }
        if current != value { store.updateLibraryItem(id, field, value) }
    }

    private func save() {
        if store.addLibraryItem(name: name, price: price, size: size, sizeUnit: unit) { dismiss() }
    }

    private func numeric(_ binding: Binding<String>) -> Binding<String> {
        Binding(get: { binding.wrappedValue }, set: { binding.wrappedValue = store.normalizeTyped(String($0.prefix(20))) })
    }
}
