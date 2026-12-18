//
//  OpenPresentations.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import Foundation

// The presentations a surface draws, in the order they were shown, so a key closes the last.
@MainActor
final class OpenPresentations {
    // MARK: - Property
    private var shown: [PlacedPresentation] = []

    // MARK: - Public
    func show(_ presentation: PlacedPresentation) {
        hide(presentation.id)
        shown.append(presentation)
    }

    func hide(_ id: UUID) {
        shown.removeAll { $0.id == id }
    }

    // Closes the last shown; whether one was.
    func closeLast() -> Bool {
        guard let last = shown.popLast() else { return false }
        last.close()
        return true
    }

    // Closes every one shown, the last first; whether one was.
    func closeAll() -> Bool {
        guard !shown.isEmpty else { return false }
        while let last = shown.popLast() { last.close() }
        return true
    }
}
