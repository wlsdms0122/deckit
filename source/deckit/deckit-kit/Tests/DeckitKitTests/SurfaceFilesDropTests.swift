//
//  SurfaceFilesDropTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import AppKit
import SwiftUI
import Testing
import Deck
@testable import DeckitKit

// A drag of files the shell carries over a surface reaches the files drop target under it.
@Suite("Surface files drop")
@MainActor
struct SurfaceFilesDropTests {
    // MARK: - Public
    @Test("a drag of files tells the innermost target under it as it comes and leaves, and it takes the drop")
    func innermost() throws {
        // Given
        let drop = DropHeard()
        let source = try Self.source(Self.board(drop))

        // When
        _ = source.input(Self.drag(100, 80))
        _ = source.input(Self.drag(20, 20))
        _ = source.input(Self.drag(21, 20))
        _ = source.input(["type": .string("dragExit")])
        let left = drop.heard
        _ = source.input(Self.drag(20, 20))
        let taken = source.input(Self.drop(["/Mods/clock"], 20, 20))
        let missed = source.input(Self.drop(["/Mods/notes"], 300, 300))

        // Then
        #expect(left == ["outer true", "outer false", "inner true", "inner false"])
        #expect(taken && !missed)
        #expect(drop.heard.suffix(3) == ["inner true", "inner false", "inner /Mods/clock"])
    }

    @Test("a drop of files where no drag was told goes to the target there, and no target is left targeted")
    func dropOnly() throws {
        // Given
        let drop = DropHeard()
        let source = try Self.source(Self.board(drop))

        // When
        let taken = source.input(Self.drop(["/Mods/a", "/Mods/b"], 150, 60))
        let none = source.input(Self.drop([], 150, 60))

        // Then
        #expect(taken && !none)
        #expect(drop.heard == ["outer /Mods/a,/Mods/b"])
    }

    // MARK: - Private
    // A target 200 by 100, and over its top left one 60 by 40, each telling `drop` what it hears.
    private static func board(_ drop: DropHeard) -> AnyView {
        let files = ShellFiles(nil)
        return AnyView(
            ZStack(alignment: .topLeading) {
                Color.clear
                    .frame(width: 200, height: 100)
                    .filesDrop(files, targeted: { drop.heard.append("outer \($0)") }) { paths in
                        drop.heard.append("outer \(paths.joined(separator: ","))")
                    }
                Color.clear
                    .frame(width: 60, height: 40)
                    .filesDrop(files, targeted: { drop.heard.append("inner \($0)") }) { paths in
                        drop.heard.append("inner \(paths.joined(separator: ","))")
                    }
            }
            .frame(width: 200, height: 100, alignment: .topLeading)
        )
    }

    private static func drag(_ x: Double, _ y: Double) -> [JSONName: JSONValue] {
        ["type": .string("dragOver"), "x": .number(x), "y": .number(y)]
    }

    private static func drop(_ paths: [String], _ x: Double, _ y: Double) -> [JSONName: JSONValue] {
        ["type": .string("drop"), "x": .number(x), "y": .number(y), "files": .array(paths.map(JSONValue.string))]
    }

    // A surface 200 by 100 drawing `root`, laid out.
    private static func source(_ root: AnyView) throws -> SurfaceSource {
        let source = SurfaceSource(
            id: 1,
            content: .view(root),
            carrier: FrameRecorder(width: 200, height: 100),
            sealed: { _, _ in }
        )
        try source.sized(width: 200, height: 100, scale: 1)
        wait(0.3, ticking: source)
        return source
    }

    // Runs the main run loop for `seconds`, `source` ticked each sixtieth of a second.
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
