import SwiftUI
import JiggerCore
import JiggerEngine

/// Which input has keyboard focus in the calculator.
enum FieldFocus: Hashable {
    case recipeName
    case target, menuPrice, servings, recipeWaste
    case extra(String)
}

/// Mix: the costing screen. The answer comes first, then what goes in, then pricing and batches.
/// iPad puts the ingredients on the left and the answer beside them.
struct CalculatorView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focus: FieldFocus?
    @State private var showPicker = false
    @State private var showReorder = false
    /// The ingredient open in the editor sheet.
    @State private var editing: EditorTarget?
    /// Whether the result at the top has scrolled away. Only the bottom bar reads it, so crossing the line
    /// redraws the bar and nothing else.
    @State private var scrolledAway = ScrolledAway()

    var body: some View {
        let totals = store.draftTotals
        GeometryReader { geo in
            // Two columns need real room, and more of it at the accessibility text sizes.
            if geo.size.width >= (typeSize.isAccessibilitySize ? 1100 : 760) {
                columns(totals)
            } else {
                stack(totals)
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("Mix")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarItems }
        .sheet(isPresented: $showReorder) { ReorderSheet(actionBar: sizeClass == .regular) }
        .sheet(isPresented: $showPicker) {
            LibraryPicker(actionBar: sizeClass == .regular) { itemID in
                showPicker = false
                if let id = store.addLine(fromLibrary: itemID) {
                    // Open the new line once the picker has gone, ready for the pour.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { editing = EditorTarget(id: id, focus: .amount) }
                }
            }
        }
        .sheet(item: $editing) { target in
            IngredientEditor(lineID: target.id, focusOnOpen: target.focus)
        }
    }

    // MARK: - Layouts

    private func columns(_ totals: RecipeTotals) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.sectionSpacing) {
                    masthead
                    exampleNotice
                    ingredients(totals)
                    otherCosts(totals)
                }
                .padding(Theme.gutter)
                .tapBackgroundToDismissKeyboard()
            }
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.sectionSpacing) {
                    ResultHeader(totals: totals)
                    PricingCard(totals: totals, focus: $focus)
                    BatchCard(totals: totals, focus: $focus)
                    CostSheetActions(focus: $focus)
                }
                .padding(Theme.gutter)
                .tapBackgroundToDismissKeyboard()
            }
            .frame(width: Theme.resultWidth)
        }
    }

    private func stack(_ totals: RecipeTotals) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.sectionSpacing) {
                    VStack(alignment: .leading, spacing: 24) {
                        masthead
                        ResultHeader(totals: totals)
                            .onGeometryChange(for: Bool?.self) { ScrolledAway.reading($0.frame(in: .scrollView).maxY) }
                                action: { scrolledAway.update($0) }
                    }
                    .id("top")
                    exampleNotice
                    ingredients(totals)
                    otherCosts(totals)
                    PricingCard(totals: totals, focus: $focus)
                    BatchCard(totals: totals, focus: $focus)
                    CostSheetActions(focus: $focus)
                }
                .padding(Theme.gutter)
                .padding(.bottom, 80)   // the end of the page scrolls clear of the bottom bar
                .frame(maxWidth: Theme.columnWidth)
                .frame(maxWidth: .infinity)
                .tapBackgroundToDismissKeyboard()
            }
            // Floats over the page rather than insetting it, so showing it never moves the page underneath.
            .overlay(alignment: .bottom) {
                // Out of the way while typing, so nothing crowds the keyboard and its Done bar.
                FloatingCostBar(scrolledAway: scrolledAway, typing: focus != nil, totals: totals) {
                    withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo("top", anchor: .top) }
                }
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button {
                store.startNewRecipe()
                DispatchQueue.main.async { focus = .recipeName }
            } label: {
                Image(systemName: "square.and.pencil")
            }
            .tint(Theme.text)
            .accessibilityLabel("New recipe")
            .accessibilityIdentifier("newRecipe")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button { focus = nil; store.saveRecipe() } label: {
                Text("Save").font(Theme.button)
            }
            .tint(store.saveStatus.isDirty ? Theme.brass : Theme.muted)
            .accessibilityLabel("Save recipe")
            .accessibilityIdentifier("saveRecipe")
        }
    }

    // MARK: - Sections

    /// The drink's name, set large, with the save state under it.
    private var masthead: some View {
        VStack(alignment: .leading, spacing: 2) {
            TextField("Name this drink", text: Binding(get: { store.draft.name }, set: { store.setRecipe(.name, String($0.prefix(80))) }))
                .font(Theme.heading(34, relativeTo: .largeTitle))
                .foregroundStyle(Theme.text)
                .minimumScaleFactor(0.5)
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .focused($focus, equals: .recipeName)
                .accessibilityLabel("Drink name")
                .accessibilityIdentifier("recipeName")
            Text(store.saveStatus.label)
                .font(Theme.detail)
                .foregroundStyle(store.saveStatus.isDirty ? Theme.muted : Theme.faint)
                .accessibilityIdentifier("saveState")
        }
    }

    @ViewBuilder
    private var exampleNotice: some View {
        if store.draft.isExample {
            VStack(alignment: .leading, spacing: 12) {
                Text("This example uses illustrative prices, not real market prices. Edit anything to match what you pay.")
                    .font(Theme.detail)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Clear example") {
                    store.clearExample()
                    DispatchQueue.main.async { focus = .recipeName }
                }
                .buttonStyle(JButtonStyle(compact: true, onCard: true))
                .accessibilityIdentifier("clearExample")
            }
            .card(padding: 16)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("exampleNotice")
        }
    }

    private func ingredients(_ totals: RecipeTotals) -> some View {
        let draft = store.draft
        let ranks = totals.shareRanks
        return VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Ingredients") {
                HStack(spacing: 8) {
                    if draft.lines.count > 1 {
                        Button { focus = nil; showReorder = true } label: {
                            Image(systemName: "arrow.up.arrow.down")
                                .font(.system(.subheadline, weight: .semibold))
                                .foregroundStyle(Theme.muted)
                                .frame(minWidth: Theme.tapTarget, minHeight: Theme.tapTarget)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressedStyle())
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        .accessibilityLabel("Reorder ingredients")
                        .accessibilityIdentifier("reorder")
                    }
                    Picker("Pour unit", selection: Binding(get: { store.settings.displayUnit }, set: { store.setDisplayUnit($0) })) {
                        Text("oz").tag("floz")
                        Text("mL").tag("ml")
                    }
                    .pickerStyle(.segmented)
                    .frame(minWidth: 112)
                    .fixedSize()
                    .accessibilityIdentifier("unitToggle")
                }
            }

            VStack(alignment: .leading, spacing: 0) {
                if draft.lines.isEmpty {
                    Text("Add the first ingredient to start costing this drink.")
                        .font(Theme.label)
                        .foregroundStyle(Theme.muted)
                        .padding(Theme.cardPadding)
                }
                ForEach(Array(draft.lines.enumerated()), id: \.element.id) { index, line in
                    if index > 0 { Hairline().padding(.leading, Theme.cardPadding + 16).padding(.trailing, Theme.cardPadding) }
                    IngredientRow(line: line, index: index, totals: totals, rank: ranks[line.id],
                                  open: { focus = nil; editing = EditorTarget(id: line.id, focus: nil) },
                                  onReorder: { focus = nil; showReorder = true })
                }
            }
            .card(padding: 0)

            AdaptiveRow {
                Button {
                    focus = nil
                    if let id = store.addLine() { editing = EditorTarget(id: id, focus: .name) }
                } label: {
                    Text("Add ingredient").lineLimit(typeSize.isAccessibilitySize ? 2 : 1).minimumScaleFactor(0.8)
                }
                .buttonStyle(JButtonStyle(prominent: true, expands: true))
                .accessibilityIdentifier("addIngredient")
                Button("From saved") { focus = nil; showPicker = true }
                    .buttonStyle(JButtonStyle(expands: typeSize.isAccessibilitySize))
                    .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
                    .accessibilityLabel("Add from My Ingredients")
                    .accessibilityIdentifier("addFromLibrary")
            }
            .disabled(!store.canAddLine)
            if !store.canAddLine {
                Text("25 ingredients is the maximum for one recipe.")
                    .font(Theme.detail)
                    .foregroundStyle(Theme.muted)
                    .accessibilityIdentifier("limitNote")
            }
        }
    }

    private func otherCosts(_ totals: RecipeTotals) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            WasteAllRow(focus: $focus).padding(Theme.cardPadding)
            Hairline().padding(.horizontal, Theme.cardPadding)
            AdditionalCostsSection(totals: totals, focus: $focus).padding(.horizontal, Theme.cardPadding)
        }
        .card(padding: 0)
    }
}

/// Remembers whether the result has scrolled out of view.
@Observable
private final class ScrolledAway {
    private(set) var value = false

    /// Two lines with a gap between them: the bar arrives once the result is nearly gone and leaves once it's
    /// well back. With a single line, a result resting right on it could flip the bar on and off without end.
    static func reading(_ bottomEdge: CGFloat) -> Bool? {
        if bottomEdge < 24 { return true }
        if bottomEdge > 120 { return false }
        return nil
    }

    func update(_ reading: Bool?) {
        guard let reading, reading != value else { return }
        value = reading
    }
}

/// Eases the cost bar in and out.
private struct FloatingCostBar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let scrolledAway: ScrolledAway
    let typing: Bool
    let totals: RecipeTotals
    let showResult: () -> Void

    var body: some View {
        let shown = scrolledAway.value && !typing
        ZStack {
            if shown {
                CostBar(totals: totals, showResult: showResult)
                    .frame(maxWidth: .infinity)
                    // The page fades out behind the bar instead of showing half a line around it.
                    .background {
                        LinearGradient(stops: [.init(color: Theme.bg.opacity(0), location: 0), .init(color: Theme.bg, location: 0.5)],
                                       startPoint: .top, endPoint: .bottom)
                            .padding(.top, -24)
                            .ignoresSafeArea(edges: .bottom)
                            .allowsHitTesting(false)
                    }
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: shown)
    }
}

/// The two numbers a bartender needs, floating above the tab bar once the result has scrolled away.
/// Tap it to go back up.
private struct CostBar: View {
    @Environment(AppStore.self) private var store
    let totals: RecipeTotals
    let showResult: () -> Void

    var body: some View {
        Button(action: showResult) {
            HStack(spacing: 24) {
                figure("Per drink", store.money(totals.drinkCost), id: "barDrinkCost", color: Theme.text)
                figure("Charge", totals.suggestedPrice.map { store.money($0) } ?? "—", id: "barSuggested",
                       color: totals.suggestedPrice == nil ? Theme.faint : Theme.brass)
                Spacer(minLength: 0)
                Image(systemName: "chevron.up")
                    .font(.system(.footnote, weight: .bold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressedStyle())
        .floatingBar()
        // A bar has to stay a bar: past this size it would cover the screen it's summarising.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, Theme.gutter)
        .padding(.bottom, 8)
        .frame(maxWidth: 480)
        .accessibilityLabel("\(store.money(totals.drinkCost)) per drink. Charge \(totals.suggestedPrice.map { store.money($0) } ?? "not set"). Back to the top")
        .accessibilityIdentifier("showSummary")
    }

    private func figure(_ label: String, _ value: String, id: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label).font(Theme.caption).foregroundStyle(Theme.muted)
            PriceText(value: value, font: Theme.figure(24, relativeTo: .title2), color: color, identifier: id)
        }
    }
}

private extension View {
    /// Apple's glass where it exists, the closest material before that.
    @ViewBuilder
    func floatingBar() -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular.tint(Theme.raised.opacity(0.9)), in: .capsule)
        } else {
            background(.regularMaterial, in: Capsule())
                .shadow(color: .black.opacity(0.2), radius: 12, y: 4)
        }
    }
}

extension DisplayRow.Tone {
    var display: DisplayTone {
        switch self {
        case .plain: return .plain
        case .good: return .good
        case .bad: return .bad
        }
    }
}
