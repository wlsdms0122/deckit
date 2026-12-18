//
//  SwitcherBoard.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import Combine
import DeckitKit

// What the main window draws: its rows, the row of apps over them, the query, the active row and the card's
// height. A new query is told to `onQuery` once, however many views draw the board.
@MainActor
final class SwitcherBoard: ObservableObject {
    // MARK: - Property
    static let placeholder = "Search apps and actions"

    @Published var items: [SwitcherItem] = []
    @Published var text = "" {
        didSet {
            if text != oldValue { onQuery(text) }
        }
    }
    @Published var active: String?
    @Published var placeholder = SwitcherBoard.placeholder
    // The row of apps over the list and the cell picked, `apps` the apps it lays, in the order they are shown.
    @Published var cells = SwitcherCells()
    // The key of the cell whose Quit menu is open, nil where none is.
    @Published var quitting: String?
    var apps: [ShellApp] = []
    // The chip naming the list an action opened, nil where none is.
    @Published var scope: QuickPickScope?
    // Each app's icon by its id, which a Now row of its mod leads with.
    @Published var icons: [String: String] = [:]
    // Each run's status on its row and what the last said under the list.
    @Published var marks = SwitcherMarks()
    // Whether Command is held, the rows showing the numbers ⌘ takes them by.
    @Published var isNumbered = false

    // Whether the rows shown wait for the answer to what is typed, Return and a number held until it comes.
    var isProvisional = false

    var onQuery: (String) -> Void = { _ in }
    var onPick: (SwitcherItem) -> Void = { _ in }
    var onQuit: (SwitcherItem) -> Void = { _ in }
    var onOpen: (ShellApp) -> Void = { _ in }
    var onHeight: (Double) -> Void = { _ in }
    var onClose: () -> Void = {}
    var onHold: (SwitcherHeld) -> Void = { _ in }
    var onTurn: () -> Void = {}

    // MARK: - Public
    // Left and Right along the row of apps while a cell is picked. Whether they did.
    func across(_ by: Int) -> Bool {
        cells.across(by)
    }

    // Up and Down through the row of apps, Down from its last line into the list and Up from the list's first row
    // onto it. Whether they moved there, the list's own arrows moving its pick where not.
    func move(_ by: Int) -> Bool {
        let first = SwitcherList.picked(items)
        let wasPicked = cells.at != nil
        guard cells.move(by, isAtTop: active == first, listHasRow: first != nil) else { return false }
        if cells.at != nil {
            active = nil
        } else if wasPicked {
            active = first
        }
        return true
    }

    // A pointer or a seat picks the cell keyed `key`, the list's row no longer.
    func point(_ key: String?) {
        cells.pick(cells.cells.firstIndex { $0.key == key })
        if cells.at != nil { active = nil }
    }

    // The cell keyed `key` chosen: its app opens, or the row turns.
    func choose(_ key: String) {
        guard let cell = cells.cells.first(where: { $0.key == key }) else { return }
        if let app = cell.app { return onOpen(app) }
        cells.turn(apps)
        active = nil
        onTurn()
    }

    // Escape: turns the grid back to the row. Whether it did.
    func back() -> Bool {
        guard cells.isGrid else { return false }
        choose(SwitcherCell.turnKey)
        return true
    }

    // Backspace in an empty field: turns the grid back to the row. Whether it did.
    func erase() -> Bool {
        text.isEmpty && back()
    }

    // Opens the Quit menu of the cell picked, an open app's. Whether it did.
    func quitMenu() -> Bool {
        guard let cell = cells.picked, cell.app?.open == true else { return false }
        quitting = cell.key
        return true
    }

    // The app of the cell keyed `key` quits, its menu closed.
    func quit(_ key: String) {
        quitting = nil
        guard let app = cells.cells.first(where: { $0.key == key })?.app else { return }
        onQuit(.app(app))
    }

    // Picks the row ⌘ with `number` names, the first nine rows that are not headings counted from 1, or holds it while
    // the rows wait for their answer. Whether one was.
    func takeNumber(_ number: Int?) -> Bool {
        guard let number, (1...SwitcherList.numberedLimit).contains(number) else { return false }
        cells.pick(nil)
        if isProvisional {
            onHold(SwitcherHeld(query: text, number: number, aimed: nil))
            return true
        }
        let numbered = SwitcherList.numbered(items)
        guard numbered.indices.contains(number - 1),
              let item = items.first(where: { $0.id == numbered[number - 1] }) else {
            return false
        }
        onPick(item)
        return true
    }

    // Return on `item`, the active row: picked, or held while the rows wait for their answer, with the row aimed at
    // where the person moved the pick.
    func enter(_ item: SwitcherItem?) {
        if let cell = cells.picked {
            return choose(cell.key)
        }
        if isProvisional {
            let aimed = active == SwitcherList.picked(items) ? nil : active
            return onHold(SwitcherHeld(query: text, number: nil, aimed: aimed))
        }
        if let item { onPick(item) }
    }

    // The answer `held` waited for came: the row it names is picked, none where the row aimed at is not in it.
    func release(_ held: SwitcherHeld) {
        if let number = held.number {
            _ = takeNumber(number)
            return
        }
        let id = held.aimed ?? active
        guard let item = items.first(where: { $0.id == id && $0.isActionable }) else { return }
        onPick(item)
    }
}
