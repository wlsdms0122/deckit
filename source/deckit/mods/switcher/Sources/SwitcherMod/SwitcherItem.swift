//
//  SwitcherItem.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// A row of the Switcher's list: a heading, an app, an action a mod gives, listed at `place`, or the row of apps.
struct SwitcherItem: Equatable {
    // MARK: - Property
    let id: String
    let kind: SwitcherItemKind
    let label: String
    let hint: String
    let app: ShellApp?
    let action: SwitcherAction?
    let place: SwitcherPlace

    // Whether picking it does something: it opens an app, or its action is runnable.
    var isActionable: Bool {
        app != nil || action?.isRunnable == true
    }

    // MARK: - Public
    // A heading; `id` tells apart two of one label, as a group named as a mod is.
    static func heading(_ label: String, id: String? = nil) -> SwitcherItem {
        SwitcherItem(
            id: "heading:\(id ?? label)",
            kind: .heading,
            label: label,
            hint: "",
            app: nil,
            action: nil,
            place: .listed
        )
    }

    // The row of apps over the list, whose cells are its own to pick.
    static var apps: SwitcherItem {
        SwitcherItem(id: "@apps", kind: .apps, label: "Apps", hint: "", app: nil, action: nil, place: .listed)
    }

    // The chip over the list this action opened: its label after its own icon, or, on the Now strip, its mod's app
    // icon `modIcon`.
    func scope(modIcon: String) -> QuickPickScope {
        if let icon = action?.icon, !icon.isEmpty {
            return QuickPickScope(label, icon: icon, isAppIcon: !DeckitIcon.draws(icon))
        }
        return QuickPickScope(label, icon: place == .now && !modIcon.isEmpty ? modIcon : nil)
    }

    static func app(_ app: ShellApp) -> SwitcherItem {
        SwitcherItem(
            id: "app:\(app.id)",
            kind: .app,
            label: app.name,
            hint: app.open ? "Open" : "",
            app: app,
            action: nil,
            place: .listed
        )
    }

    static func action(_ action: SwitcherAction, at index: Int, place: SwitcherPlace = .listed) -> SwitcherItem {
        SwitcherItem(
            id: "\(place == .listed ? "action" : "\(place)"):\(action.mod):\(index):\(action.label)",
            kind: .action,
            label: action.label,
            hint: action.hint,
            app: nil,
            action: action,
            place: place
        )
    }
}
