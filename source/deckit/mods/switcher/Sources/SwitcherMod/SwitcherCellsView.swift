//
//  SwitcherCellsView.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The row of apps over the Switcher's list, as the kit's listbox laid in `SwitcherCells.columns` columns: each app's
// icon over its name, a dot under the icon of one open and a badge on one asking for attention, and the cell that turns
// the row, "More" while it is a row and "Fewer" while it is the grid, the letters typed matched drawn heavier. It reads
// as a listbox named "Apps"; a press on a cell leaves the keys to the field. An open app's cell has a Quit menu, under
// it as the board opens it or where the secondary press falls.
struct SwitcherCellsView: View {
    // MARK: - Property
    // The room between cells, as `.switcher-apps-row` lays them.
    static let spacing: Double = 4

    @Environment(\.shellLook) private var look
    @ObservedObject var board: SwitcherBoard

    var body: some View {
        DeckitListbox(
            board.cells.cells,
            key: \.key,
            active: Binding(
                get: { board.cells.picked?.key },
                set: { board.point($0) }
            ),
            name: "Apps",
            label: { name(of: $0) },
            choose: { board.choose($0.key) },
            focuses: false,
            columns: SwitcherCells.columns,
            spacing: Self.spacing
        ) { cell, picked in
            drawn(cell, picked: picked)
                .deckitMenu(isPresented: quitShown(cell), items: quitItems(cell))
                .deckitContextMenu {
                    board.point(cell.key)
                    return quitItems(cell)
                }
        }
        .padding(.top, 2)
        .padding(.bottom, 6)
    }

    // MARK: - Private
    private func name(of cell: SwitcherCell) -> String {
        cell.app?.name ?? (board.cells.isGrid ? "Fewer" : "More")
    }

    private func quitShown(_ cell: SwitcherCell) -> Binding<Bool> {
        Binding(
            get: { board.quitting == cell.key },
            set: { shown in
                if !shown, board.quitting == cell.key { board.quitting = nil }
            }
        )
    }

    private func quitItems(_ cell: SwitcherCell) -> [MenuItem] {
        guard let app = cell.app, app.open else { return [] }
        return [MenuItem("Quit \(app.name)") { board.quit(cell.key) }]
    }

    // `text` with the scalars at `at` bold, each run of them as one part.
    private func lit(_ text: String, _ at: [Int]) -> AttributedString {
        let marked = Set(at)
        var drawn = AttributedString()
        var run = ""
        var isBold = false
        for (index, scalar) in text.unicodeScalars.enumerated() {
            if marked.contains(index) != isBold {
                drawn += part(run, isBold: isBold)
                run = ""
                isBold.toggle()
            }
            run.unicodeScalars.append(scalar)
        }
        return drawn + part(run, isBold: isBold)
    }

    private func part(_ text: String, isBold: Bool) -> AttributedString {
        var part = AttributedString(text)
        if isBold { part.inlinePresentationIntent = .stronglyEmphasized }
        return part
    }

    private func drawn(_ cell: SwitcherCell, picked: Bool) -> some View {
        let token = look.token
        return VStack(spacing: 6) {
            icon(cell, token)
                .frame(width: AppIconSize.grid.points, height: AppIconSize.grid.points)
            Text(lit(name(of: cell), cell.lit))
                .font(.system(size: 11))
                .foregroundStyle(token.text.color)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .padding(.horizontal, 4)
        .background(
            (picked ? token.selected.color : .clear),
            in: RoundedRectangle(cornerRadius: DeckitToken.controlRadius * 2)
        )
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func icon(_ cell: SwitcherCell, _ token: TokenLook) -> some View {
        if let app = cell.app {
            DeckitAppIcon(app.icon, size: .grid)
                .overlay(alignment: .bottom) {
                    if app.open {
                        Circle()
                            .fill(token.text.color)
                            .frame(width: 4, height: 4)
                            .offset(y: 5)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if app.attention {
                        Circle()
                            .fill(token.alert.color)
                            .frame(width: 12, height: 12)
                            .offset(x: 2, y: -2)
                    }
                }
        } else {
            Image(systemName: board.cells.isGrid ? "minus" : "ellipsis")
                .font(.system(size: 18))
                .foregroundStyle(token.muted.color)
                .frame(width: 40, height: 40)
                .background(token.fill.color, in: Circle())
        }
    }
}
