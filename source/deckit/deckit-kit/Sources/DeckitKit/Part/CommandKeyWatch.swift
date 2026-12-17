//
//  CommandKeyWatch.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import AppKit

// The Command key held down or let go in the process's windows, told to `heard` once each time it changes, from
// `start()` until `stop()`.
@MainActor
final class CommandKeyWatch {
    // MARK: - Property
    private var monitor: Any?
    private var isHeld = false

    // MARK: - Initializer
    init() {}

    // MARK: - Public
    func start(_ heard: @escaping (Bool) -> Void) {
        stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.change(event.modifierFlags.contains(.command), heard)
            return event
        }
    }

    // The watch ended, a key held told let go.
    func stop(_ heard: ((Bool) -> Void)? = nil) {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if let heard { change(false, heard) }
    }

    // MARK: - Private
    private func change(_ held: Bool, _ heard: (Bool) -> Void) {
        guard held != isHeld else { return }
        isHeld = held
        heard(held)
    }
}
