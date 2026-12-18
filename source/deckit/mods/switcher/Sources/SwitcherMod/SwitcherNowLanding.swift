//
//  SwitcherNowLanding.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// The Now actions as the mods asked answer them: each mod's first, then each one's second, and so on, across those
// answered so far, `SwitcherGiven.nowLimit` at most. `onLanded` is told once the last mod answered.
@MainActor
final class SwitcherNowLanding {
    // MARK: - Property
    private var answered: [String: [SwitcherAction]] = [:]
    private var waiting: Set<String>
    private var waiters: [CheckedContinuation<Void, Never>] = []

    var onLanded: () -> Void = {}

    var actions: [SwitcherAction] {
        let buckets = answered.keys.sorted().compactMap { answered[$0] }
        var actions: [SwitcherAction] = []
        for depth in 0..<(buckets.map(\.count).max() ?? 0) {
            actions += buckets.filter { $0.count > depth }.map { $0[depth] }
        }
        return Array(actions.prefix(SwitcherGiven.nowLimit))
    }

    var isLanded: Bool {
        waiting.isEmpty
    }

    // MARK: - Initializer
    init(asking mods: Set<String>) {
        waiting = mods
    }

    // MARK: - Public
    func land(_ actions: [SwitcherAction], of mod: String) {
        guard waiting.remove(mod) != nil else { return }
        answered[mod] = actions
        guard isLanded else { return }
        wake()
        onLanded()
    }

    // Returns once every mod answered, or `wait` passed.
    func settle(within wait: Duration) async {
        guard !isLanded else { return }
        let timer = Task { [weak self] in
            try? await Task.sleep(for: wait)
            self?.wake()
        }
        await withCheckedContinuation { waiters.append($0) }
        timer.cancel()
    }

    // MARK: - Private
    private func wake() {
        let woken = waiters
        waiters = []
        woken.forEach { $0.resume() }
    }
}
