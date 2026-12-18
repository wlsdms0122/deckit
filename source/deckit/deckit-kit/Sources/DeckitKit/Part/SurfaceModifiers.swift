//
//  SurfaceModifiers.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import AppKit

// The modifier keys held in a surface, as the app puts them, a change told to each part that hears them.
@MainActor
final class SurfaceModifiers {
    // MARK: - Property
    private(set) var held: NSEvent.ModifierFlags = []
    private var hearers: [UUID: (NSEvent.ModifierFlags) -> Void] = [:]

    // MARK: - Public
    // The part `id` hears each change of the keys held, `action` told the keys held after it.
    func hear(_ id: UUID, _ action: @escaping (NSEvent.ModifierFlags) -> Void) {
        hearers[id] = action
    }

    func drop(_ id: UUID) {
        hearers[id] = nil
    }

    // The keys held are now `flags`, told to each part that hears them once they changed.
    func change(to flags: NSEvent.ModifierFlags) {
        guard flags != held else { return }
        held = flags
        for action in hearers.values { action(flags) }
    }
}
