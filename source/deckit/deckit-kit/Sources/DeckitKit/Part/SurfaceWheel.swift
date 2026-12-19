//
//  SurfaceWheel.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import Foundation

// The parts of a surface that take the wheel, each where it is laid: a turn at a point goes to the smallest of those
// laid over it.
@MainActor
final class SurfaceWheel {
    // MARK: - Property
    private var takers: [UUID: WheelTaker] = [:]

    // MARK: - Public
    // The part `id` laid at `frame`, `action` hearing each turn over it.
    func hold(_ id: UUID, at frame: CGRect, _ action: @escaping (CGVector) -> Void) {
        takers[id] = WheelTaker(frame: frame, action: action)
    }

    func drop(_ id: UUID) {
        takers[id] = nil
    }

    // A turn by `delta`, down and to the right, at `point` from the surface's top left: whether a part took it.
    func turn(at point: CGPoint, by delta: CGVector) -> Bool {
        let over = takers.values.filter { $0.frame.contains(point) }
        guard let taker = over.min(by: { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }) else {
            return false
        }
        taker.action(delta)
        return true
    }
}
