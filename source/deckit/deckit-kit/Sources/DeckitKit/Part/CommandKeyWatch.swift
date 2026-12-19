//
//  CommandKeyWatch.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import AppKit

// The Command key held down or let go in the process's windows, or in `surface` as the app puts its keys, told to
// `heard` once each time it changes, from `start()` until `stop()`.
@MainActor
final class CommandKeyWatch {
    // MARK: - Property
    private let id = UUID()
    private var monitor: Any?
    private var surface: SurfaceModifiers?
    private var isHeld = false

    // MARK: - Initializer
    init() {}

    // MARK: - Public
    func start(_ surface: SurfaceModifiers?, _ heard: @escaping (Bool) -> Void) {
        stop()
        self.surface = surface
        surface?.hear(id) { [weak self] flags in self?.change(flags.contains(.command), heard) }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.change(event.modifierFlags.contains(.command), heard)
            return event
        }
    }

    // The watch ended, a key held told let go.
    func stop(_ heard: ((Bool) -> Void)? = nil) {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        surface?.drop(id)
        surface = nil
        if let heard { change(false, heard) }
    }

    // MARK: - Private
    private func change(_ held: Bool, _ heard: (Bool) -> Void) {
        guard held != isHeld else { return }
        isHeld = held
        heard(held)
    }
}
