//
//  FollowTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/5/26.
//

import Testing
import Deck
import DeckitSystem
@testable import DeckitShell

// The host window following a seat: the stage laid in that seat's view, the following bar over it taking the
// machine's press and keys, and what ends the following.
@Suite("Follow")
@MainActor
struct FollowTests {
    // MARK: - Property
    private let desktop = Desktop(
        stage: RecordingStage(),
        machine: RecordingMachine(),
        overlay: Overlay { _, _, _ in false },
        state: KeptState(folder: "shell")
    )

    // MARK: - Initializer
    // Windows 1 and 2 open, 2 key for the local seat; s1 sits and presses window 1.
    init() {
        desktop.bar = 28
        for id in [1, 2] { open(id) }
        desktop.pressed(by: Desktop.local, 2)
        desktop.sit("s1", name: "Ann")
        desktop.pressed(by: "s1", 1)
    }

    // MARK: - Test
    @Test("following a seat shows its view in the host window: its order and its key window, under its bar")
    func shows() throws {
        // Given
        let own = view
        // When
        let began = desktop.follow("s1")
        let colour = desktop.seated.first { $0.id == "s1" }?.colour
        // Then
        #expect(began)
        #expect(own == "1,2*")
        #expect(view == "2,1*", "in s1's order, its key window drawn key")
        #expect(desktop.following.shown == Following.Shown(name: "Ann", colour: colour ?? "", bar: 28))
        #expect(desktop.seated.first { $0.id == "s1" }?.following == true)
    }

    @Test("following a seat leaves out the windows it minimized")
    func minimized() {
        // Given
        desktop.click(2, .minimize, by: "s1")
        // When
        _ = desktop.follow("s1")
        // Then
        #expect(view == "1*")
    }

    @Test("while it follows, the following bar is laid over all of the stage and takes every press")
    func takes() throws {
        // When
        _ = desktop.follow("s1")
        // Then
        let last = try #require(laid(desktop.laidLayers.last))
        #expect(last.page === desktop.following)
        #expect(last.rect == Rect(x: 0, y: 0, width: 1280, height: 800) && last.input == nil)
    }

    @Test("a move does not end it, and the local seat's cursor shows as another seat's does")
    func move() throws {
        // Given
        _ = desktop.follow("s1")
        // When
        desktop.following.onMoved(Point(x: 300, y: 300))
        // Then
        #expect(desktop.followed == "s1")
        let cursor = try #require(desktop.cursors.first { $0.id == Desktop.local })
        #expect(cursor.at == Point(x: 300, y: 300))
    }

    @Test("the machine's press ends it: the local seat's view is its own again, as it left it")
    func press() {
        // Given
        let own = view
        _ = desktop.follow("s1")
        desktop.following.onMoved(Point(x: 300, y: 300))
        // When
        desktop.following.onPress()
        // Then
        #expect(desktop.followed == nil)
        #expect(view == own)
        #expect(!desktop.cursors.contains { $0.id == Desktop.local }, "no cursor of the local seat's")
        #expect(!desktop.laidLayers.contains { laid($0)?.page === desktop.following })
    }

    @Test("a shell key ends it and does no more until a key is let go")
    func shellKey() {
        // Given
        var asked: [Int] = []
        desktop.onCloseAsked = { id in asked.append(id) }
        let own = view
        _ = desktop.follow("s1")
        // When
        let taken = desktop.pressKey("closeWindow")
        let held = desktop.pressKey("closeWindow")
        let ending = desktop.laidLayers.compactMap(laid).last
        _ = desktop.unfollowed(down: false)
        let after = desktop.pressKey("closeWindow")
        // Then
        #expect(taken && held && view == own)
        #expect(ending?.page === desktop.following && ending?.input == [], "the bar has the keyboard, taking no press")
        #expect(after && asked == [2], "the key does what it does once let go")
    }

    @Test("a key ends it, and so does the seat it follows leaving")
    func ends() {
        // Given
        let own = view
        _ = desktop.follow("s1")
        // When
        let ending = desktop.unfollowed(down: true)
        let byKey = view
        _ = desktop.unfollowed(down: false)
        _ = desktop.follow("s1")
        desktop.leave("s1")
        // Then
        #expect(ending && byKey == own)
        #expect(desktop.followed == nil && view == own)
    }

    @Test("while it follows a seat, the band a cursor is cut against last is the host's bar across the top")
    func band() async throws {
        // Given
        desktop.sit("s2", name: "Bo")
        _ = try await desktop.entered("s2", pointer("move", at: Point(x: 900, y: 150)))
        // When
        _ = desktop.follow("s1")
        // Then
        let under = try #require(desktop.cursors.first { $0.id == "s2" }?.under)
        #expect(under.last == Marks.Cover(x: 0, y: 0, width: 1280, height: 28, radius: 0))
    }

    // MARK: - Private
    // The windows laid, back to front, the key one marked `*`.
    private var view: String {
        desktop.laidLayers.compactMap { layer -> String? in
            guard case let .page(page as WindowFrame, _, _, _, _, _) = layer,
                let id = desktop.windowDrawing(page)
            else { return nil }
            return "\(id)" + (page.key ? "*" : "")
        }.joined(separator: ",")
    }

    private func laid(_ layer: Stage.Layer?) -> (page: any StagePage, rect: Rect, input: [Rect]?)? {
        guard case let .page(page, rect, _, input, _, _)? = layer else { return nil }
        return (page, rect, input)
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
            size: Size(width: 400, height: 300),
            minimum: Size(width: 0, height: 0),
            bar: Layout.Bar(),
            title: "w\(id)",
            activates: true
        )
    }
}
