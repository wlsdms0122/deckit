//
//  SwitcherCells.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// The row of apps over the Switcher's list, as the web's view model lays it: with nothing typed the first `row` apps
// and a cell that turns the row to a grid of every app and back, typed the apps whose name or keywords match, ranked,
// and inside a list an action opened none. `at` is the cell picked, nil where the pick is in the list.
struct SwitcherCells: Equatable {
    // MARK: - Property
    // The apps shown in the row before it turns to every app.
    static let row = 5
    // The cells across a line of the grid, the last one of the row the cell that turns it.
    static let columns = row + 1

    private(set) var cells: [SwitcherCell] = []
    private(set) var at: Int?
    private(set) var isGrid = false

    // The cell picked, nil where the pick is in the list.
    var picked: SwitcherCell? {
        at.flatMap { cells.indices.contains($0) ? cells[$0] : nil }
    }

    // MARK: - Public
    // Lays the cells for `apps`, in the order they are shown, what is typed and whether a list an action opened is
    // searched; the cell picked stays on its key, or on the first where its key is gone.
    mutating func lay(_ apps: [ShellApp], query: String, isInside: Bool) {
        let kept = picked?.key
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        if isInside {
            cells = []
        } else if !trimmed.isEmpty {
            cells = Self.matched(apps, trimmed).prefix(Self.row).compactMap { found in
                found.item.app.map { SwitcherCell(key: $0.id, app: $0, lit: found.match.at) }
            }
        } else {
            let shown = isGrid ? apps : Array(apps.prefix(Self.row))
            cells = shown.map(SwitcherCell.of) + (isGrid || apps.count > Self.row ? [.turn] : [])
        }
        if isInside || !trimmed.isEmpty {
            isGrid = false
        }
        guard at != nil else { return }
        at = cells.isEmpty ? nil : max(cells.firstIndex { $0.key == kept } ?? 0, 0)
    }

    // Picks the first cell where something is typed and a cell matches, none otherwise, as a new query does.
    mutating func pickFirst(query: String) {
        let typed = !query.trimmingCharacters(in: .whitespaces).isEmpty
        at = typed && !cells.isEmpty ? 0 : nil
    }

    // Picks the cell at `index`, none where it is out of the row.
    mutating func pick(_ index: Int?) {
        at = index.flatMap { cells.indices.contains($0) ? $0 : nil }
    }

    // Left and Right along the row, or the grid's lines, a step past either end staying. Whether a cell is picked.
    mutating func across(_ by: Int) -> Bool {
        guard let at else { return false }
        self.at = min(max(at + by, 0), cells.count - 1)
        return true
    }

    // Up and Down a line of cells; Down from the last line into the list where `listHasRow`, to the last cell where it
    // has none or the grid is shown; Up from the list's first row, `isAtTop`, onto the first cell. Whether it stepped.
    mutating func move(_ by: Int, isAtTop: Bool, listHasRow: Bool) -> Bool {
        guard let at else {
            guard by < 0, isAtTop, !cells.isEmpty else { return false }
            self.at = 0
            return true
        }
        let to = at + by * Self.columns
        if cells.indices.contains(to) {
            self.at = to
        } else if by > 0, !isGrid, listHasRow {
            self.at = nil
        } else if by > 0 {
            self.at = cells.count - 1
        }
        return true
    }

    // Turns the row to every app in `apps` and back, the cell that turns it picked.
    mutating func turn(_ apps: [ShellApp]) {
        isGrid.toggle()
        lay(apps, query: "", isInside: false)
        at = cells.count - 1
    }

    // MARK: - Private
    // The apps whose name or keywords match `query`, best first; a keyword never beats a match found in the name.
    private static func matched(_ apps: [ShellApp], _ query: String) -> [SwitcherFound] {
        let found = apps.compactMap { app -> SwitcherFound? in
            let keywords = MatchField(app.keywords.joined(separator: " "), weight: 0.8, cap: .inside)
            let fields = [MatchField(app.name, isName: true), keywords]
            return Match.find(in: fields, query).map { SwitcherFound(item: .app(app), match: $0) }
        }
        let sorted = found.enumerated().sorted { left, right in
            if left.element.match.beats(right.element.match) { return true }
            if right.element.match.beats(left.element.match) { return false }
            return left.offset < right.offset
        }
        return sorted.map(\.element)
    }
}
