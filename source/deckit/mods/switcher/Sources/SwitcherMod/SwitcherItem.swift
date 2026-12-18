//
//  SwitcherItem.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// A row of the Switcher's list: a heading, an app, or an action a mod gives.
struct SwitcherItem: Equatable {
    // MARK: - Property
    let id: String
    let kind: SwitcherItemKind
    let label: String
    let hint: String
    let app: ShellApp?
    let action: SwitcherAction?

    // MARK: - Public
    // A heading; `id` tells apart two of one label, as a group named as a mod is.
    static func heading(_ label: String, id: String? = nil) -> SwitcherItem {
        SwitcherItem(
            id: "heading:\(id ?? label)",
            kind: .heading,
            label: label,
            hint: "",
            app: nil,
            action: nil
        )
    }

    static func app(_ app: ShellApp) -> SwitcherItem {
        SwitcherItem(
            id: "app:\(app.id)",
            kind: .app,
            label: app.name,
            hint: app.open ? "Open" : "",
            app: app,
            action: nil
        )
    }

    static func action(_ action: SwitcherAction, at index: Int) -> SwitcherItem {
        SwitcherItem(
            id: "action:\(action.mod):\(index):\(action.label)",
            kind: .action,
            label: action.label,
            hint: action.hint,
            app: nil,
            action: action
        )
    }
}
