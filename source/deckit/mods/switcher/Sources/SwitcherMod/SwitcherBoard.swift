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
    // Each app's icon by its id, which a Now row of its mod leads with.
    @Published var icons: [String: String] = [:]
    // Each run's status on its row and what the last said under the list.
    @Published var marks = SwitcherMarks()
    // Whether Command is held, the rows showing the numbers ⌘ takes them by.
    @Published var isNumbered = false

    var onQuery: (String) -> Void = { _ in }
    var onPick: (SwitcherItem) -> Void = { _ in }
    var onQuit: (SwitcherItem) -> Void = { _ in }
    var onHeight: (Double) -> Void = { _ in }
    var onClose: () -> Void = {}

    // MARK: - Public
    // Picks the row ⌘ with `number` names, the first nine rows that are not headings counted from 1. Whether one was.
    func takeNumber(_ number: Int?) -> Bool {
        let numbered = SwitcherList.numbered(items)
        guard let number, numbered.indices.contains(number - 1),
              let item = items.first(where: { $0.id == numbered[number - 1] }) else {
            return false
        }
        onPick(item)
        return true
    }
}
