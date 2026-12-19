//
//  ToastStack.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import Foundation

// The toasts shown at once, as `ui.toast` keeps them: the oldest first, `most` at most, one more closing the oldest.
public struct ToastStack {
    // MARK: - Property
    public static let most = 4

    public private(set) var notes: [ToastNote] = []

    // MARK: - Initializer
    public init() {}

    // MARK: - Public
    // `text` told as the newest toast.
    public mutating func tell(_ text: String, kind: ToastKind = .done, action: PartAction? = nil) {
        notes.append(ToastNote(text, kind: kind, action: action))
        notes.removeFirst(max(0, notes.count - Self.most))
    }

    public mutating func close(_ id: UUID) {
        notes.removeAll { $0.id == id }
    }
}
