//
//  SwitcherBoard.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import Combine
import DeckitKit

// What the main window draws: its rows, the query, the active row and the card's height. A new query is told to
// `onQuery` once, however many views draw the board.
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
    var onHeight: (Double) -> Void = { _ in }
    var onClose: () -> Void = {}
    var onHold: (SwitcherHeld) -> Void = { _ in }

    // MARK: - Public
    // Picks the row ⌘ with `number` names, the first nine rows that are not headings counted from 1, or holds it while
    // the rows wait for their answer. Whether one was.
    func takeNumber(_ number: Int?) -> Bool {
        guard let number, (1...SwitcherList.numberedLimit).contains(number) else { return false }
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
        if isProvisional {
            let aimed = active == SwitcherList.picked(items, query: text) ? nil : active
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
