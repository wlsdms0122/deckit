//
//  ToastNote.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import Foundation

// One toast of a stack: its `text`, its `kind` and, for a failure, the `action` it offers.
public struct ToastNote: Identifiable {
    // MARK: - Property
    public let id = UUID()
    public let text: String
    public let kind: ToastKind
    public let action: PartAction?

    // MARK: - Initializer
    public init(_ text: String, kind: ToastKind = .done, action: PartAction? = nil) {
        self.text = text
        self.kind = kind
        self.action = action
    }
}
