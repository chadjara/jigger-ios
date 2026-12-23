import SwiftUI
import JiggerCore
import JiggerEngine

/// The answer, first: what the drink costs, what to charge, and where the money goes.
struct ResultHeader: View {
    @Environment(AppStore.self) private var store
    let totals: RecipeTotals

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            AdaptiveRow(alignment: .lastTextBaseline, spacing: 16) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Cost per drink").font(Theme.label).foregroundStyle(Theme.muted)
                    PriceText(value: store.money(totals.drinkCost), font: Theme.figure(68),
                              color: totals.hasCost ? Theme.text : Theme.faint, identifier: "drinkCost")
                        .flushFigure(68)
                }
                .layoutPriority(1)
                RowSpacer()
                VStack(alignment: .leading, spacing: 0) {
                    Text("Charge").font(Theme.label).foregroundStyle(Theme.muted)
                    PriceText(value: totals.suggestedPrice.map { store.money($0) } ?? "—", font: Theme.figure(40, relativeTo: .title),
                              color: totals.suggestedPrice == nil ? Theme.faint : Theme.brass, identifier: "suggestedPrice")
                        .flushFigure(40, relativeTo: .title)
                }
            }
            if totals.hasCost { CostStrip(totals: totals) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One slim bar split by each ingredient's share of the cost, in recipe order, with the biggest one named.
private struct CostStrip: View {
    @Environment(AppStore.self) private var store
    let totals: RecipeTotals

    var body: some View {
        let ranks = totals.shareRanks
        let parts = store.draft.lines.compactMap { l in totals.shares[l.id].map { (id: l.id, share: $0) } }.filter { $0.share > 0 }
        let extras = totals.drinkCost > 0 ? totals.extrasCost / totals.drinkCost * 100 : 0
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { geo in
                let count = parts.count + (extras > 0 ? 1 : 0)
                let gap: CGFloat = count > 12 ? 1 : 2
                let room = max(geo.size.width - gap * CGFloat(max(count - 1, 0)), 0)
                HStack(spacing: gap) {
                    ForEach(parts, id: \.id) { part in
                        Rectangle().fill(Theme.share(rank: ranks[part.id] ?? 4)).frame(width: width(part.share, room))
                    }
                    if extras > 0 { Rectangle().fill(Theme.line).frame(width: width(extras, room)) }
                }
            }
            .frame(height: 8)
            .clipShape(Capsule())
            .accessibilityHidden(true)
            if let top = biggestCostDriver(totals), let share = totals.shares[top.id],
               let line = store.draft.lines.first(where: { $0.id == top.id }) {
                let name = store.resolve(line).name
                Text("\(name.isEmpty ? "One ingredient" : name) is \(formatPct(share, places: 0)) of the cost")
                    .font(Theme.detail)
                    .foregroundStyle(Theme.muted)
                    .accessibilityIdentifier("biggestCost")
            }
        }
    }

    private func width(_ share: Decimal, _ room: CGFloat) -> CGFloat {
        room * CGFloat(NSDecimalNumber(decimal: share).doubleValue) / 100
    }
}

extension RecipeTotals {
    /// Each costed line's place by share of cost, biggest first. Ties keep a stable order.
    var shareRanks: [String: Int] {
        let order = shares.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
        return Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1.key, $0) })
    }
}
