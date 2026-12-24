import SwiftUI
import PDFKit
import JiggerCore

/// Puts the chosen cocktails together on one page (more only when they won't fit), to preview, share or print.
struct CocktailExportView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    /// Saved recipes, A–Z.
    let recipes: [Recipe]
    /// Close along the bottom instead of the top (regular-width screens; see `sheetActionBar`).
    var closeInBar = false

    @State private var chosen: Set<String>
    @State private var options = CocktailPageOptions()
    @State private var query = ""
    @State private var made: Made?
    @State private var previewing = false
    /// iPhone Duo keeps a rail for its status area on the right. There the top bar, with its Close button,
    /// scrolls away with the list, so Close moves to the bar that stays.
    @State private var besideRail = false

    /// Everything the page depends on.
    private struct Request: Equatable {
        var chosen: Set<String>
        var options: CocktailPageOptions
    }

    private struct Made {
        let request: Request
        let file: PDFFile
    }

    init(recipes: [Recipe], closeInBar: Bool = false) {
        self.recipes = recipes
        self.closeInBar = closeInBar
        _chosen = State(initialValue: Set(recipes.map(\.id)))
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    toggle("Ingredients and pours", $options.ingredients, id: "export.ingredients")
                    toggle("Cost and profit", $options.costs, id: "export.costs")
                    toggle("Menu price", $options.menuPrice, id: "export.menuPrice")
                } header: {
                    FormHeader("Show on the page")
                } footer: {
                    FormNote("Leave cost and profit off for a sheet that staff or guests may see.")
                }
                .listRowBackground(Theme.surface)
                .listRowSeparatorTint(Theme.line)

                Section {
                    if shown.isEmpty {
                        ContentUnavailableView.search(text: query)
                    } else {
                        ForEach(shown) { row($0) }
                    }
                } header: {
                    AdaptiveRow {
                        FormHeader("Cocktails")
                        RowSpacer()
                        HStack(spacing: 20) {
                            Button("Select all") { chosen.formUnion(shown.map(\.id)) }
                                .accessibilityIdentifier("export.all")
                            Button("Clear") { chosen.subtract(shown.map(\.id)) }
                                .accessibilityIdentifier("export.none")
                        }
                        .font(Theme.label)
                        .foregroundStyle(Theme.text)
                        .buttonStyle(.borderless)
                    }
                    .textCase(nil)
                }
                .listRowBackground(Theme.surface)
                .listRowSeparatorTint(Theme.line)
            }
            .listStyle(.insetGrouped)
            .contentMargins(.top, 8, for: .scrollContent)
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            // At the top on every device: iOS would otherwise put it down where the export buttons are.
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search recipes")
            .keyboardDoneBar()
            .safeAreaInset(edge: .bottom, spacing: 0) { bar }
            .navigationDestination(isPresented: $previewing) {
                PDFPreview(data: made?.file.data ?? Data())
                    .ignoresSafeArea(edges: .bottom)
                    .background(Theme.bg.ignoresSafeArea())
                    .navigationTitle("Preview")
                    .navigationBarTitleDisplayMode(.inline)
                    .sheetActionBar(closeInBar || besideRail, [SheetAction(id: "preview.back", title: "Back", prominent: false) { previewing = false }])
            }
            .navigationTitle("Export Cocktails")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !closeInBar && !besideRail {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { dismiss() } label: { Text("Close").font(Theme.body) }
                            .tint(Theme.text)
                            .accessibilityIdentifier("export.close")
                    }
                }
            }
        }
        .pageSheet()
        // Laying out pages takes a moment, so wait until the choices settle.
        .task(id: request) {
            guard !chosen.isEmpty else { return }
            try? await Task.sleep(for: .milliseconds(300))
            if !Task.isCancelled { _ = file() }
        }
    }

    private var request: Request { Request(chosen: chosen, options: options) }

    private var shown: [Recipe] {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return recipes }
        let found = Set(store.filteredRecipes(query).map(\.id))
        return recipes.filter { found.contains($0.id) }
    }

    /// The page for the current choices, laid out only if they changed since last time.
    private func file() -> PDFFile {
        let now = request
        if let made, made.request == now { return made.file }
        let file = CostSheetPDF.fitting { store.cocktailPage(now.chosen, options: now.options, textSize: $0) }
        made = Made(request: now, file: file)
        return file
    }

    /// "8 cocktails · fits on 1 page"
    private var summary: String {
        guard !chosen.isEmpty else { return "Choose at least one cocktail" }
        let count = "\(chosen.count) cocktail\(chosen.count == 1 ? "" : "s")"
        guard let made, made.request == request else { return count }
        return made.file.pages == 1 ? "\(count) · fits on 1 page" : "\(count) · \(made.file.pages) pages"
    }

    private func toggle(_ title: String, _ value: Binding<Bool>, id: String) -> some View {
        Toggle(isOn: value) { Text(title).foregroundStyle(Theme.text) }
            .tint(Theme.brass)
            .accessibilityIdentifier(id)
    }

    private func row(_ recipe: Recipe) -> some View {
        let on = chosen.contains(recipe.id)
        let name = recipe.name.isEmpty ? "Untitled drink" : recipe.name
        return Button {
            if on { chosen.remove(recipe.id) } else { chosen.insert(recipe.id) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(on ? Theme.brass : Theme.faint)
                    .accessibilityHidden(true)
                Text(name).font(Theme.name).foregroundStyle(Theme.text).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("export.pick.\(recipe.name)")
    }

    private var bar: some View {
        VStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(summary)
                    .font(Theme.label)
                    .foregroundStyle(Theme.muted)
                    .accessibilityIdentifier("export.summary")
                Spacer(minLength: 12)
                Button("Preview") { hideKeyboard(); _ = file(); previewing = true }
                .font(Theme.buttonSmall)
                .foregroundStyle(Theme.text)
                .frame(minHeight: Theme.tapTarget)
                .opacity(chosen.isEmpty ? 0.4 : 1)
                .disabled(chosen.isEmpty)
                .accessibilityIdentifier("export.preview")
            }
            HStack(spacing: 12) {
                if closeInBar {
                    Button { dismiss() } label: { Text("Close") }
                        .buttonStyle(JButtonStyle(expands: true))
                        .accessibilityIdentifier("export.close")
                } else if besideRail {
                    Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 12) }
                        .buttonStyle(JButtonStyle())
                        .accessibilityLabel("Close")
                        .accessibilityIdentifier("export.close")
                }
                Button { PDFActions.print(file(), store: store) } label: { Text("Print") }
                    .buttonStyle(JButtonStyle(expands: true))
                    .disabled(chosen.isEmpty)
                    .accessibilityIdentifier("export.print")
                Button { PDFActions.share(file(), store: store) } label: { Text(besideRail ? "Share" : "Share PDF") }
                    .buttonStyle(JButtonStyle(prominent: true, expands: true))
                    .disabled(chosen.isEmpty)
                    .accessibilityLabel("Share PDF")
                    .accessibilityIdentifier("export.share")
            }
        }
        .padding(.leading, Theme.gutter)
        .padding(.trailing, besideRail ? 0 : Theme.gutter)   // the cards run right up to the rail
        .padding(.top, 4)
        .padding(.bottom, 12)
        .background(Theme.bg)
        // Always on screen, so it stops growing before it would crowd out the list.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .onGeometryChange(for: Bool.self) { $0.safeAreaInsets.trailing > 40 } action: { besideRail = $0 }
    }
}

/// The finished pages, exactly as they'll print. Pinch to zoom.
private struct PDFPreview: UIViewRepresentable {
    let data: Data

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.document = PDFDocument(data: data)
        view.autoScales = true
        view.backgroundColor = .clear
        view.accessibilityIdentifier = "export.pages"
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {}
}
