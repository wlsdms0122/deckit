//
//  SurfaceSourceAnimationTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/17/26.
//

import AppKit
import SwiftUI
import Testing
@testable import DeckitKit

// What a surface's own tick renders of an animation, its frames taken by a recorder.
@Suite("SurfaceSourceAnimation")
@MainActor
struct SurfaceSourceAnimationTests {
    // MARK: - Property
    private static let width = 200
    private static let height = 40

    // MARK: - Public
    // The block moves 180 points in a second; the recorder's last frame is read at three times while it does.
    @Test("a sweep renders between, marked or not, and an idle surface is neither laid out nor rendered", arguments: [
        false, true
    ])
    func sweep(marked: Bool) throws {
        let recorder = FrameRecorder(width: Self.width, height: Self.height)
        let mover = BlockMover()
        let source = Self.source(AnyView(MovingBlock(mover: mover, marked: marked)), recorder)
        defer { source.end() }
        try source.sized(width: Double(Self.width), height: Double(Self.height), scale: 1)
        let layouts = LayoutCounter(source)
        Self.wait(0.5, ticking: source)
        let start = recorder.place
        layouts.count = 0
        recorder.reset()
        Self.wait(1, ticking: source)
        let idleLayouts = layouts.count
        let idleRenders = recorder.renders
        layouts.count = 0
        recorder.reset()
        mover.moving = true
        withAnimation(.linear(duration: 1)) {
            mover.place = 180
        } completion: {
            mover.moving = false
        }
        var places: [Int] = []
        for _ in 0..<3 {
            Self.wait(0.3, ticking: source)
            places.append(recorder.place ?? -1)
        }
        Self.wait(0.1, ticking: source)
        let sweepLayouts = layouts.count
        let sweepRenders = recorder.renders
        Self.wait(0.4, ticking: source)
        let end = recorder.place
        let between = Set(places.filter { $0 > 0 && $0 < 180 })
        print(
            "sweep marked \(marked): idle layouts \(idleLayouts) renders \(idleRenders);",
            "sweep places \(places) layouts \(sweepLayouts) renders \(sweepRenders) end \(String(describing: end))"
        )

        #expect(start == 0)
        #expect(idleLayouts <= 2, "idle layouts \(idleLayouts)")
        #expect(idleRenders <= 1, "idle renders \(idleRenders)")
        #expect(between.count >= 2, "places \(places)")
        #expect(end == 180)
    }

    // A spinner shown a second, unmarked and marked: its turn never lays its host out, and its layer's render shows
    // none of it, so marked it renders each tick a picture that never changes.
    @Test("a spinner's turn is in no render, unmarked or marked", arguments: [false, true])
    func spinner(marked: Bool) throws {
        let recorder = FrameRecorder(width: Self.width, height: Self.height)
        let source = Self.source(AnyView(Spinner(marked: marked)), recorder)
        defer { source.end() }
        try source.sized(width: Double(Self.width), height: Double(Self.height), scale: 1)
        let layouts = LayoutCounter(source)
        Self.wait(0.5, ticking: source)
        layouts.count = 0
        recorder.reset()
        Self.wait(1, ticking: source)
        print(
            "spinner marked \(marked): layouts \(layouts.count) renders \(recorder.renders)",
            "looks \(recorder.looks.count)"
        )

        #expect(layouts.count == 0)
        #expect(marked || recorder.renders == 0, "renders \(recorder.renders)")
        #expect(recorder.looks.count <= 1, "looks \(recorder.looks.count)")
    }

    // MARK: - Private
    private static func source(_ root: AnyView, _ recorder: FrameRecorder) -> SurfaceSource {
        SurfaceSource(id: 1, content: .view(root), frames: recorder) { _, _ in }
    }

    // Runs the main run loop for `seconds`, `source` ticked each sixtieth of a second as its fallback timer ticks it:
    // its own ticker gave none in a test process.
    private static func wait(_ seconds: Double, ticking source: SurfaceSource) {
        let end = Date(timeIntervalSinceNow: seconds)
        var next = Date()
        while Date() < end {
            RunLoop.main.run(mode: .default, before: min(next, end))
            guard Date() >= next else { continue }
            source.tick()
            next = Date(timeIntervalSinceNow: 1.0 / 60)
        }
    }
}
