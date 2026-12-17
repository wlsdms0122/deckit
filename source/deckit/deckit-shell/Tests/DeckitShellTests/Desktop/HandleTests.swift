//
//  HandleTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/17/26.
//

import Testing
import Deck
import DeckitSystem
@testable import DeckitShell

// A window's handles: one for each seat whose pointer is in a reach of it, where Layout.alongOf puts it.
@Suite("Handle")
@MainActor
struct HandleTests {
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
    @Test("a seat's pointer in a side's reach gives the window a handle abreast of it, gone as it leaves")
    func side() async throws {
        // Given
        open(1)
        desktop.sit("s1", name: "Ann")
        let frame = try #require(desktop.windowsNow("s1").first).frame
        let colour = try #require(desktop.seated.first { $0.id == "s1" }?.colour)
        // When
        _ = try await desktop.entered("s1", move(to: Point(x: frame.x + frame.width + 3, y: frame.y + 100)))
        // Then
        let point = Point(x: frame.width + 3, y: 100)
        #expect(laidHandles == [WindowHandle(seat: "s1", colour: colour, edge: .right, point: point)])
        let size = Size(width: frame.width, height: frame.height)
        let across = frame.width - 2 * Layout.radius
        let quarter = Double.pi * Layout.handleRadius / 2
        #expect(Layout.alongOf(size, edge: .right, point: point) == across + quarter + 100 - Layout.radius)
        // When
        _ = try await desktop.entered("s1", move(to: Point(x: frame.x + 200, y: frame.y + 200)))
        // Then
        #expect(laidHandles == [])
    }

    @Test("two seats in reaches of a window give it two handles")
    func two() async throws {
        // Given
        open(1)
        desktop.sit("s1", name: "Ann")
        desktop.sit("s2", name: "Ben")
        let frame = try #require(desktop.windowsNow("s1").first).frame
        // When
        _ = try await desktop.entered("s1", move(to: Point(x: frame.x + frame.width + 3, y: frame.y + 100)))
        _ = try await desktop.entered("s2", move(to: Point(x: frame.x + 200, y: frame.y + frame.height + 3)))
        // Then
        #expect(laidHandles?.map(\.seat) == ["s1", "s2"])
        #expect(laidHandles?.map(\.edge) == [.right, .bottom])
        #expect(laidHandles?.last?.point == Point(x: 200, y: frame.height + 3))
    }

    // MARK: - Private
    private var laidHandles: [WindowHandle]? { // of the one window open
        desktop.laidLayers.lazy.compactMap { layer -> [WindowHandle]? in
            guard case let .page(page as WindowFrame, _, _, _, _, _) = layer else { return nil }
            return page.handles
        }.first
    }

    private func move(to point: Point) -> [JSONName: JSONValue] {
        [
            "event": .string("pointer"),
            "type": .string("move"),
            "x": .number(point.x),
            "y": .number(point.y)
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
