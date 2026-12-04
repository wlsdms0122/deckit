//
//  MainClock.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// The machine's time since it started, a frame due each 60th of a second.
@MainActor
public final class MainClock: DesktopClock {
    // MARK: - Property
    public var now: Double {
        ProcessInfo.processInfo.systemUptime * 1000
    }

    // MARK: - Initializer
    public init() {}

    // MARK: - Public
    public func later(_ run: @escaping @MainActor () -> Void) {
        after(1000 / 60, run)
    }

    public func after(_ ms: Double, _ run: @escaping @MainActor () -> Void) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(ms))
            run()
        }
    }
}
