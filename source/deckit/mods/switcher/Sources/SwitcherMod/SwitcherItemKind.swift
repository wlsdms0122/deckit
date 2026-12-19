//
//  SwitcherItemKind.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

// What a row of the Switcher's list is; `apps` is the row of apps over it, no option of the list.
enum SwitcherItemKind: Equatable {
    case heading
    case app
    case action
    case apps
}
