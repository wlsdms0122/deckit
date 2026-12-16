//
//  SurfaceAnimation.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// Whether a surface's content has a marked part running, told by `update` as its root reads it, and whether its
// surface is due a render for it: each tick while one runs, and once after the last stops.
@MainActor
final class SurfaceAnimation {
    // MARK: - Property
    private(set) var running = false
    private var stopped = false

    // MARK: - Public
    func update(_ running: Bool) {
        if self.running && !running { stopped = true }
        self.running = running
    }

    // Whether this tick renders for the animation, a stop told once.
    func due() -> Bool {
        defer { stopped = false }
        return running || stopped
    }
}
