//
//  RecordingClock.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

@testable import DeckitShell

// A desktop's clock that goes on only as a test runs it, a frame due each 8 ms.
@MainActor
final class RecordingClock: DesktopClock {
    // MARK: - Property
    private(set) var now: Double = 0
    private var due: [@MainActor () -> Void] = []
    private var waiting: [(at: Double, run: @MainActor () -> Void)] = []

    // MARK: - Initializer
    // MARK: - Lifecycle
    func later(_ run: @escaping @MainActor () -> Void) {
        due.append(run)
    }

    func after(_ ms: Double, _ run: @escaping @MainActor () -> Void) {
        waiting.append((now + ms, run))
    }

    // MARK: - Public
    // `ms` ms go by, 8 at a time, each frame due then run, and each wait over.
    func run(_ ms: Double) {
        for _ in stride(from: 0, to: ms, by: 8) {
            now += 8
            let frames = due
            due = []
            frames.forEach { $0() }
            let over = waiting.filter { $0.at <= now }
            waiting.removeAll { $0.at <= now }
            over.forEach { $0.run() }
        }
    }

    // MARK: - Private
}
