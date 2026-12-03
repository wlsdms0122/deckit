//
//  MotionTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
@testable import DeckitShell

// The motion, from cli/test/desktop.js's tilingChecks on `MOTION`: each `#expect` one of its checks on the same inputs,
// named as it.
@Suite("Motion")
struct MotionTests {
    // MARK: - Test
    // a window's frame moves by the move spring for its way, never past where it goes, and a motion cut short starts
    // the next from where it is drawn, its speed carried on
    @Test("a window's frame moves by the move spring for its way, never past where it goes")
    func move() {
        // Given
        let from = Motion.Drawn(x: 0, y: 0, width: 400, height: 300, opacity: 1)
        let to = Motion.Drawn(x: 600, y: 200, width: 800, height: 600, opacity: 1)

        // When
        let motion = Motion.motionOf(from: from, to: to, role: .move, now: 0)
        let xs = stride(from: 0, through: motion.length + 16, by: 4).map { Motion.motionAt(motion, $0).value.x }
        let cut = Motion.motionAt(motion, 60)
        let back = Motion.motionOf(from: cut.value, to: from, role: .move, now: 60, velocity: cut.velocity)
        let onward = Motion.motionOf(from: cut.value, to: to, role: .move, now: 60, velocity: cut.velocity)
        let past = stride(from: 60, through: 60 + onward.length, by: 2).map { Motion.motionAt(onward, $0).value.x }
            .max() ?? 0

        // Then
        #expect(
            zip(xs, xs.dropFirst()).allSatisfy { $1 >= $0 } && (xs.max() ?? 0) <= 600 && xs.last == 600
                && motion.length > 279 && abs(Motion.motionAt(back, 60).value.x - cut.value.x) < 1e-9
                && Motion.motionAt(back, 68).value.x > cut.value.x && past <= 600,
            Comment(
                rawValue: "a window's frame moves by the move spring for its way, never past where it goes, and a "
                    + "motion cut short starts the next from where it is drawn, its speed carried on"
            )
        )
    }

    // a window drawn into a rect is scaled alike both ways to fit inside it, centred in it, and one drawn into its own
    // frame is drawn as it is
    @Test("a window drawn into a rect is scaled alike both ways to fit inside it, centred in it")
    func scaleInto() {
        // Given
        let frame = Rect(x: 0, y: 0, width: 400, height: 300)

        // When
        let intoTile = Motion.scaleInto(frame, Rect(x: 8, y: 423, width: 48, height: 48))

        // Then
        #expect(
            intoTile == Motion.Scale(by: 0.12, x: 8, y: 429) && Motion.scaleInto(frame, frame) == nil,
            Comment(
                rawValue: "a window drawn into a rect is scaled alike both ways to fit inside it, centred in it, and "
                    + "one drawn into its own frame is drawn as it is"
            )
        )
    }
}
