//
//  PartAction.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

// What a notice or a toast offers under its text: the button's label and what a press on it runs.
public struct PartAction {
    // MARK: - Property
    public let label: String
    public let run: () -> Void

    // MARK: - Initializer
    public init(_ label: String, run: @escaping () -> Void) {
        self.label = label
        self.run = run
    }
}
