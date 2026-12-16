//
//  HeldSurfaces.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/16/26.
//

import IOSurface
import DeckitShell

// A surface holder a test fills by hand: what it holds, what it watches and what it dropped.
@MainActor
final class HeldSurfaces: SurfaceHolder {
    // MARK: - Property
    var held: [Int: IOSurfaceRef] = [:]
    var drawer: pid_t?
    private(set) var watchers: [Int: () -> Void] = [:]
    private(set) var dropped: [Int] = []

    // MARK: - Public
    func surface(of id: Int) -> IOSurfaceRef? {
        held[id]
    }

    func watch(_ id: Int, _ heard: @escaping () -> Void) {
        watchers[id] = heard
    }

    func drop(_ id: Int) {
        dropped.append(id)
        held[id] = nil
        watchers[id] = nil
    }
}
