//
//  ChangeListeners.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import Foundation

// Who hears a change with nothing said of it: each listener `listen` takes is told by `tell`, in the order it came,
// until the off it returns or `clear` lets it go.
@MainActor
final class ChangeListeners {
    // MARK: - Property
    private var listeners: [Int: () -> Void] = [:]
    private var next = 0

    // MARK: - Public
    func listen(_ listener: @escaping () -> Void) -> Off {
        next += 1
        let id = next
        listeners[id] = listener
        return Off { [weak self] in self?.listeners[id] = nil }
    }

    func tell() {
        for id in listeners.keys.sorted() { listeners[id]?() }
    }

    func clear() {
        listeners = [:]
    }
}
