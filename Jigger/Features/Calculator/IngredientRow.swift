import SwiftUI
import JiggerCore
import JiggerEngine

/// One ingredient: name, pour and package at a glance, and what the pour costs.
/// Tap to edit it in a form; touch and hold for duplicate, move and delete.
struct IngredientRow: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var markHeight: CGFloat = 16
    let line: Line
    let index: Int
    let totals: RecipeTotals
    /// The row's shade in the cost strip, by share of cost.
    let rank: Int?
    let open: () -> Void
    /// Opens the drag-to-reorder list.
    let onReorder: () -> Void

    var body: some View {
        let resolved = store.resolve(line)
        let item = store.libraryItem(line.libId)
        let result = totals.line(line.id)
        let hasError = !(result?.errors.isEmpty ?? true)
        let name = resolved.name

        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Capsule()
                .fill(hasError ? Theme.danger : rank.map(Theme.share) ?? Theme.line)
                .frame(width: 4, height: markHeight)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
                .accessibilityHidden(true)

            AdaptiveRow(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(name.isEmpty ? "New ingredient" : name)
                        .font(Theme.name)
                        .foregroundStyle(name.isEmpty ? Theme.faint : Theme.text)
                        .accessibilityIdentifier(id("name"))
                    Text(detail(resolved, result))
                        .font(Theme.detail)
                        .foregroundStyle(hasError ? Theme.danger : Theme.muted)
                        .accessibilityIdentifier(hasError ? id("error") : id("detail"))
                    if item != nil {
                        Label(line.priceOverride ? "Custom price" : "My Ingredients", systemImage: "bookmark.fill")
                            .labelStyle(TagLabelStyle())
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(line.priceOverride ? "From My Ingredients, custom price" : "From My Ingredients")
                            .accessibilityIdentifier(id("tag"))
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                RowSpacer()
                VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
                    PriceText(value: store.lineCostText(result), font: Theme.figure(23, relativeTo: .title3),
                              color: result?.status == .ok ? Theme.text : Theme.faint, identifier: id("cost"))
                    if let share = totals.shares[line.id], share > 0 {
                        Text(formatPct(share, places: 0)).font(Theme.caption).foregroundStyle(Theme.faint)
                            .accessibilityLabel(store.lineShareText(result, totals: totals))
                    }
                }
                .layoutPriority(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, Theme.cardPadding)
        .padding(.vertical, 16)
        .contentShape(Rectangle())
        .onTapGesture(perform: open)
        .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .contextMenu { menu }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Ingredient \(index + 1), \(name.isEmpty ? "new ingredient" : name), \(store.lineCostText(result))")
        .accessibilityHint("Opens the ingredient. Touch and hold for more options.")
        .accessibilityAction(named: "Edit", open)
        .accessibilityIdentifier("row\(index)")
    }

    @ViewBuilder
    private var menu: some View {
        Button(action: open) { Label("Edit", systemImage: "pencil") }
        Button { store.duplicateLine(line.id) } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
            .disabled(!store.canAddLine)
        Divider()
        ForEach(LineMove.allCases, id: \.self) { move in
            Button { store.moveLine(line.id, move) } label: { Label(move.label, systemImage: move.systemImage) }
                .disabled(!store.canMoveLine(line.id, move))
        }
        Button(action: onReorder) { Label("Reorder…", systemImage: "line.3.horizontal") }
        Divider()
        Button(role: .destructive) { store.removeLine(line.id) } label: { Label("Remove", systemImage: "trash") }
    }

    /// "2 oz · $24.99 for 750 mL", or what's still needed / wrong.
    private func detail(_ resolved: Line, _ result: LineResult?) -> String {
        if let result, let message = result.errorMessages.first { return message }
        var missing: [String] = []
        if resolved.price.trimmingCharacters(in: .whitespaces).isEmpty { missing.append("price") }
        if resolved.size.trimmingCharacters(in: .whitespaces).isEmpty { missing.append("package size") }
        if line.amount.trimmingCharacters(in: .whitespaces).isEmpty { missing.append("pour") }
        if !missing.isEmpty { return "Add the " + missing.joined(separator: ", ") }
        let unit = store.unitLabel(store.displayAmountUnit(line), pour: true)
        return "\(store.displayAmount(line)) \(unit) · \(store.money(typed: resolved.price)) for \(store.packageLabel(size: resolved.size, unit: resolved.sizeUnit))"
    }

    private func id(_ part: String) -> String { "row\(index).\(part)" }
}

/// A small icon and caption, set close together.
struct TagLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            configuration.icon.imageScale(.small)
            configuration.title
        }
        .font(Theme.caption)
        .foregroundStyle(Theme.faint)
    }
}

extension LineMove {
    var systemImage: String {
        switch self {
        case .top: return "arrow.up.to.line"
        case .up: return "arrow.up"
        case .down: return "arrow.down"
        case .bottom: return "arrow.down.to.line"
        }
    }
}
