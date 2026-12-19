//
//  SwitcherHeld.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

// Return or a number pressed while a list an action opened waits for the answer to `query`, run once it comes: the
// row ⌘ with `number` takes, else the row `aimed` at, else the active one.
struct SwitcherHeld: Equatable {
    // MARK: - Property
    let query: String
    let number: Int?
    let aimed: String?
}
