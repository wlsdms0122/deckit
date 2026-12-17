//
//  SurfaceTicker.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import AppKit

// Ticks on the first screen's display link, or on a 60 Hz timer where that link gives no tick in its first 0.3 s (a
// display asleep gives none) or no screen is found.
@MainActor
final class SurfaceTicker: NSObject {
    // MARK: - Property
    private let tick: () -> Void
    private var link: CADisplayLink?
    private var timer: Timer?
    private var ticks = 0

    // MARK: - Initializer
    init(_ tick: @escaping () -> Void) {
        self.tick = tick
    }

    // MARK: - Public
    func start() {
        guard link == nil, timer == nil else { return }
        guard let screen = NSScreen.screens.first else { return startTimer() }
        let link = screen.displayLink(target: self, selector: #selector(ticked(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard let self, self.ticks == 0, let link = self.link else { return }
            link.invalidate()
            self.link = nil
            self.startTimer()
        }
    }

    func stop() {
        link?.invalidate()
        link = nil
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Private
    @objc private func ticked(_ link: CADisplayLink) {
        ticked()
    }

    private func ticked() {
        ticks += 1
        tick()
    }

    private func startTimer() {
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.ticked() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}
