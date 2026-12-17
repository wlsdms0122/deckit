//
//  MenuItem.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

// A row of a kit menu: its label, and what a press on it runs once the menu has closed.
public struct MenuItem {
    // MARK: - Property
    let label: String
    let run: () -> Void

    // MARK: - Initializer
    public init(_ label: String, run: @escaping () -> Void) {
        self.label = label
        self.run = run
    }
}
