//
//  SurfaceSourceReleaseTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import AppKit
import SwiftUI
import Testing
@testable import DeckitKit

// What a surface lets go of once it ended: its content, and what its content holds.
@Suite("SurfaceSourceRelease")
@MainActor
struct SurfaceSourceReleaseTests {
    // MARK: - Public
    @Test("an ended surface no one holds lets go of its content's view and what that view holds")
    func ended() throws {
        weak var held: BlockMover?
        try autoreleasepool {
            let mover = BlockMover()
            held = mover
            let recorder = FrameRecorder(width: 40, height: 40)
            let source = SurfaceSource(id: 1, content: .view(AnyView(MovingBlock(mover: mover))), carrier: recorder) {
                _, _ in
            }
            try source.sized(width: 40, height: 40, scale: 1)
            source.tick()
            RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.1))
            source.end()
        }
        RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.2))

        #expect(held == nil)
    }
}
