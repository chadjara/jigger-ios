import SwiftUI
import JiggerCore
import JiggerEngine

/// Saved recipes with live costs (they follow My Ingredients prices), search, open, duplicate and delete with undo.
struct RecipesView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var query = ""
    @State private var exporting = false
    let openCalculator: () -> Void

    var body: some View {
        let list = store.filteredRecipes(query)
        List {
            if store.recipes.isEmpty {
                EmptyStateView(systemImage: "book.closed", title: "No saved recipes yet",
                               message: "Cost a drink in Mix and tap Save. It shows up here, and its cost follows your bottle prices.",
                               actionTitle: "Go to Mix", action: openCalculator)
                    .listRowBackground(Color.clear)
            } else if list.isEmpty {
                ContentUnavailableView.search(text: query).listRowBackground(Color.clear)
            } else {
                ForEach(list) { recipe in
                    RecipeRow(recipe: recipe) {
                        store.openRecipe(recipe.id)
                        openCalculator()
                    }
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) { store.deleteRecipe(recipe.id) } label: { Label("Delete", systemImage: "trash") }
                        Button { store.duplicateRecipe(recipe.id) } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                            .tint(.gray)
                    }
                    .contextMenu {
                        Button { store.openRecipe(recipe.id); openCalculator() } label: { Label("Open", systemImage: "pencil") }
                        Button { store.duplicateRecipe(recipe.id) } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                        Button(role: .destructive) { store.deleteRecipe(recipe.id) } label: { Label("Delete", systemImage: "trash") }
                    }
                    .listRowBackground(Theme.surface)
                    .listRowSeparatorTint(Theme.line)
                }
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, 16, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .background(Theme.bg.ignoresSafeArea())
        .searchable(text: $query, prompt: "Search recipes")
        .navigationTitle("Saved Recipes")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { exporting = true } label: { Label("Export cocktails…", systemImage: "checklist") }
                        .accessibilityIdentifier("exportCocktails")
                    Divider()
                    Button { PDFActions.share(store.recipeBook(), store: store) } label: {
                        Label("Share full recipe book", systemImage: "square.and.arrow.up")
                    }
                    Button { PDFActions.print(store.recipeBook(), store: store) } label: {
                        Label("Print full recipe book", systemImage: "printer")
                    }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .tint(Theme.text)
                .disabled(store.recipes.isEmpty)
                .accessibilityLabel("Export or print recipes")
                .accessibilityIdentifier("recipesPDF")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { store.startNewRecipe(); openCalculator() } label: { Image(systemName: "square.and.pencil") }
                    .tint(Theme.text)
                    .accessibilityLabel("New recipe")
                    .accessibilityIdentifier("newRecipeFromList")
            }
        }
        .sheet(isPresented: $exporting) {
            CocktailExportView(recipes: store.recipesByName, closeInBar: sizeClass == .regular)
        }
    }
}

private struct RecipeRow: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize
    let recipe: Recipe
    let open: () -> Void

    var body: some View {
        let t = store.totals(recipe)
        HStack(spacing: 4) {
            AdaptiveRow {
                VStack(alignment: .leading, spacing: 4) {
                    Button(action: open) {
                        Text(recipe.name.isEmpty ? "Untitled drink" : recipe.name)
                            .font(Theme.name)
                            .foregroundStyle(Theme.text)
                            .multilineTextAlignment(.leading)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("open.\(recipe.name)")
                    Text(detail(t)).font(Theme.detail).foregroundStyle(Theme.muted)
                }
                RowSpacer()
                VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 0) {
                    let hasPrice = t.bevCostPct != nil
                    Text(hasPrice ? formatPct(t.bevCostPct) : store.money(t.suggestedPrice))
                        .font(Theme.figure(23, relativeTo: .title3))
                        .foregroundStyle(Theme.text)
                    Text(hasPrice ? "beverage cost" : "to charge").font(Theme.caption).foregroundStyle(Theme.faint)
                }
                .layoutPriority(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Menu {
                Button { open() } label: { Label("Open", systemImage: "pencil") }
                Button { store.duplicateRecipe(recipe.id) } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                Button(role: .destructive) { store.deleteRecipe(recipe.id) } label: { Label("Delete", systemImage: "trash") }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.faint)
                    .frame(width: Theme.tapTarget, height: Theme.tapTarget)
                    .contentShape(Rectangle())
            }
            .padding(.trailing, -12)
            .accessibilityLabel("Actions for \(recipe.name)")
            .accessibilityIdentifier("actions.\(recipe.name)")
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .onTapGesture(perform: open)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("recipe.\(recipe.name)")
    }

    /// "$3.69 cost · $14.00 price"
    private func detail(_ t: RecipeTotals) -> String {
        let cost = "\(store.money(t.drinkCost)) cost"
        guard t.bevCostPct != nil else { return cost }
        return cost + " · \(store.money(typed: recipe.menuPrice)) price"
    }
}
