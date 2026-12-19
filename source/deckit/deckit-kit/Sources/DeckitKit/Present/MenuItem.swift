//
//  MenuItem.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

// A row of a kit menu: its label, whether it is marked checked, and what a press on it runs once the menu has closed.
public struct MenuItem {
    // MARK: - Property
    let label: String
    let isChecked: Bool
    let run: () -> Void

    // MARK: - Initializer
    public init(_ label: String, isChecked: Bool = false, run: @escaping () -> Void) {
        self.label = label
        self.isChecked = isChecked
        self.run = run
    }
}
