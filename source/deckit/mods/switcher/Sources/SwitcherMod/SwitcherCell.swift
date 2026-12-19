//
//  SwitcherCell.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// A cell of the row of apps over the Switcher's list: an app, or the cell that turns the row to every app and back,
// which has none. `lit` are the letters of its app's name what is typed matched, by their place among its scalars.
struct SwitcherCell: Equatable {
    // MARK: - Property
    // The key of the cell that turns the row.
    static let turnKey = "@turn"

    let key: String
    let app: ShellApp?
    var lit: [Int] = []

    var isTurn: Bool {
        app == nil
    }

    // MARK: - Public
    static func of(_ app: ShellApp) -> SwitcherCell {
        SwitcherCell(key: app.id, app: app)
    }

    static var turn: SwitcherCell {
        SwitcherCell(key: turnKey, app: nil)
    }
}
