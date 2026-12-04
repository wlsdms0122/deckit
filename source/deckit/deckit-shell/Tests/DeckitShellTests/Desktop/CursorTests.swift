//
//  CursorTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/5/26.
//

import Testing
import Deck
import DeckitSystem
@testable import DeckitShell

// The seats' cursors: the surface they are drawn in, laid over the stage while seats are told apart, and each
// cursor's state as it is drawn.
@Suite("Cursor")
@MainActor
struct CursorTests {
    // MARK: - Property
    private let clock = RecordingClock()
    private let desktop: Desktop

    // MARK: - Initializer
    init() {
        desktop = Desktop(
            stage: RecordingStage(),
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell"),
            clock: clock
        )
    }

    // MARK: - Test
    @Test("the cursors' surface is laid over all the stage, taking no pointer, while more than one seat sits")
    func surface() {
        // Given
        open(1)
        let alone = cursorsLaid()
        // When
        desktop.sit("s1", name: "Ann")
        let laid = cursorsLaid()
        desktop.leave("s1")
        // Then
        #expect(alone == nil, "not for the local seat alone")
        #expect(laid?.rect == Rect(x: 0, y: 0, width: 1280, height: 800), "over all the stage, in front")
        #expect(laid?.input == [], "taking the pointer nowhere")
        #expect(cursorsLaid() == nil, "taken off as the last other seat leaves")
    }

    @Test("a seat's press under the cursors' surface reaches the window laid under it")
    func pressUnder() async throws {
        // Given
        open(1)
        desktop.sit("s1", name: "Ann")
        let frame = try #require(desktop.windowsNow("s1").first).frame
        // When
        let answered = try await desktop.entered("s1", pointer("down", at: Point(x: frame.x + 100, y: frame.y + 100)))
        // Then
        #expect(answered["over"] == .number(1))
    }

    @Test("a seat's cursor is at its point, covered by what lies over what it is over on the viewer's screen")
    func covered() async throws {
        // Given
        open(1)
        desktop.sit("s1", name: "Ann")
        let frame = try #require(desktop.windowsNow("s1").first).frame
        let inWindow = Point(x: frame.x + 100, y: frame.y + 100)
        let bare = Point(x: frame.x + frame.width + 10, y: frame.y + 10)
        // When
        let none = desktop.cursors
        _ = try await desktop.entered("s1", pointer("move", at: bare))
        let onDesktop = try #require(desktop.cursors.first)
        _ = try await desktop.entered("s1", pointer("move", at: inWindow))
        let onWindow = try #require(desktop.cursors.first)
        // Then
        #expect(none.isEmpty, "no cursor for a pointer nowhere yet")
        #expect(onDesktop.at == bare && onDesktop.colour == desktop.seated.last?.colour, "in its colour")
        #expect(onDesktop.under?.count == 2, "under the window and the band of the host's bar")
        #expect(onWindow.at == inWindow && onWindow.under?.count == 1, "under the band alone")
        #expect(!onWindow.glide, "drawn where its pointer is at once")
    }

    @Test("a press leaves a ring while its button is held, and the seat's user's name folds once the pointer rests")
    func pressAndName() async throws {
        // Given
        desktop.sit("s1", name: "Ann")
        let from = Point(x: 900, y: 600)
        // When
        _ = try await desktop.entered("s1", pointer("down", at: from))
        _ = try await desktop.entered("s1", pointer("move", at: Point(x: 950, y: 650)))
        let held = try #require(desktop.cursors.first)
        _ = try await desktop.entered("s1", pointer("up", at: Point(x: 950, y: 650)))
        let let_go = try #require(desktop.cursors.first)
        clock.run(Marks.name + 100)
        let rests = try #require(desktop.cursors.first)
        // Then
        #expect(held.press == from && held.named)
        #expect(held.name == "Ann", "named by the seat's user")
        #expect(let_go.press == nil)
        #expect(!rests.named)
    }

    @Test("the cursor of the seat whose view the host window shows is not drawn")
    func followed() async throws {
        // Given
        desktop.sit("s1", name: "Ann")
        _ = try await desktop.entered("s1", pointer("move", at: Point(x: 10, y: 10)))
        // When
        _ = desktop.follow("s1")
        // Then
        #expect(desktop.cursors.isEmpty)
    }

    // MARK: - Private
    private func cursorsLaid() -> (rect: Rect, input: [Rect]?)? {
        guard case let .page(page, rect, _, input, _, _)? = desktop.laidLayers.last, page is SeatCursors else {
            return nil
        }
        return (rect, input)
    }

    private func pointer(_ type: String, at point: Point) -> [JSONName: JSONValue] {
        var event: [JSONName: JSONValue] = [
            "event": .string("pointer"),
            "type": .string(type),
            "x": .number(point.x),
            "y": .number(point.y)
        ]
        if type != "move" {
            event["button"] = .number(0)
            event["count"] = .number(1)
        }
        return event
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
