//
//  SwitcherSwitch.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

// A switch under way through the apps open: their ids in the order they were last in front, the one picked, and
// whether the row is shown.
struct SwitcherSwitch: Equatable {
    // MARK: - Property
    var ids: [String]
    var at: Int
    var isShown: Bool
}
