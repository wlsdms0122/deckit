//
//  RingTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/5/26.
//

import Testing
import Deck
import DeckitSystem
@testable import DeckitShell

// The rings round a window's frame: one in the colour of each seat whose key window it is, while seats are told
// apart.
@Suite("Ring")
@MainActor
struct RingTests {
    // MARK: - Property
    private let desktop: Desktop

    // MARK: - Initializer
    init() {
        desktop = Desktop(
            stage: RecordingStage(),
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell"),
            clock: RecordingClock()
        )
    }

    // MARK: - Test
    @Test("a window is ringed in the colour of the one seat whose key window it is")
    func one() throws {
        // Given
        open(1)
        desktop.press(1)
        // When
        desktop.sit("s1", name: "Ann")
        // Then
        let local = try #require(desktop.seated.first?.colour)
        #expect(laidRings == [local])
    }

    @Test("a window key for two seats is ringed in both colours, in the order they sat")
    func two() async throws {
        // Given
        open(1)
        desktop.press(1)
        desktop.sit("s1", name: "Ann")
        let frame = try #require(desktop.windowsNow("s1").first).frame
        // When
        _ = try await desktop.entered("s1", press(at: Point(x: frame.x + 100, y: frame.y + 100)))
        // Then
        #expect(laidRings == desktop.seated.map(\.colour))
        #expect(laidRings?.count == 2)
    }

    @Test("no window is ringed while seats are not told apart")
    func alone() {
        // Given
        open(1)
        desktop.press(1)
        desktop.sit("s1", name: "Ann")
        // When
        desktop.leave("s1")
        // Then
        #expect(laidRings == [])
    }

    // MARK: - Private
    private var laidRings: [String]? { // of the one window open
        desktop.laidLayers.lazy.compactMap { layer -> [String]? in
            guard case let .page(page as WindowFrame, _, _, _, _, _) = layer else { return nil }
            return page.rings
        }.first
    }

    private func press(at point: Point) -> [JSONName: JSONValue] {
        [
            "event": .string("pointer"),
            "type": .string("down"),
            "x": .number(point.x),
            "y": .number(point.y),
            "button": .number(0),
            "count": .number(1)
        ]
    }

    private func open(_ id: Int) {
        desktop.open(
            id,
            mod: "mod-a",
            name: "w\(id)",
            page: nil,
            size: Size(width: 720, height: 480),
            minimum: Size(width: 0, height: 0),
            bar: Layout.Bar(),
            title: "w\(id)",
            activates: true
        )
    }
}
