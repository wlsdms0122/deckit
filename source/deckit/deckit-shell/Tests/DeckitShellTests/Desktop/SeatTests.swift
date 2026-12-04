//
//  SeatTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
import Deck
import DeckitSystem
@testable import DeckitShell

// A seat's devices entering the desktop: each press hits what that seat sees, in its own order.
@Suite("Seat")
@MainActor
struct SeatTests {
    // MARK: - Property
    private let desktop = Desktop(
        stage: RecordingStage(),
        machine: RecordingMachine(),
        overlay: Overlay { _, _, _ in false },
        state: KeptState(folder: "shell")
    )

    // MARK: - Test
    @Test("a seat not at the desktop is refused not found")
    func notSeated() async {
        // Given
        let event: [JSONName: JSONValue] = ["event": .string("key"), "type": .string("down")]
        // Then
        await #expect(throws: CallError("the seat is not at the desktop", kind: "NOT_FOUND", stage: "call")) {
            try await desktop.entered("s1", event)
        }
    }

    @Test("a seat's press lays the windows in its own order, those it minimized left out")
    func ownOrder() {
        // Given
        for id in [1, 2] { open(id) }
        desktop.sit("s1", name: "Ann")
        // When
        desktop.pressed(by: "s1", 1)
        let front = desktop.layers(of: "s1").count
        desktop.click(1, .minimize, by: "s1")
        // Then
        #expect(desktop.windowsNow("s1").map(\.minimized) == [false, true], "s1 minimized window 1 alone")
        #expect(desktop.windowsNow().map(\.minimized) == [false, false], "the local seat minimized none")
        #expect(desktop.layers(of: "s1").count < front, "window 1 is left out of what s1 sees")
    }

    @Test("a seat's drag of a title bar moves the window and its click of close asks it closed")
    func frame() async throws {
        // Given
        var asked: [Int] = []
        desktop.onCloseAsked = { id in asked.append(id) }
        open(1)
        desktop.sit("s1", name: "Ann")
        let from = try #require(desktop.windowsNow("s1").first).frame
        let bar = Point(x: from.x + from.width / 2, y: from.y + Layout.titleBarHeight / 2)
        // When
        _ = try await desktop.entered("s1", pointer("down", at: bar))
        _ = try await desktop.entered("s1", pointer("move", at: Point(x: bar.x + 30, y: bar.y + 40)))
        _ = try await desktop.entered("s1", pointer("up", at: Point(x: bar.x + 30, y: bar.y + 40)))
        let moved = try #require(desktop.windowsNow("s1").first).frame
        let close = try #require(Layout.buttonsOf().first { $0.button == .close }).rect
        let button = Point(x: moved.x + close.x + close.width / 2, y: moved.y + close.y + close.height / 2)
        _ = try await desktop.entered("s1", pointer("down", at: button))
        _ = try await desktop.entered("s1", pointer("up", at: button))
        // Then
        #expect(Point(x: moved.x - from.x, y: moved.y - from.y) == Point(x: 30, y: 40))
        #expect(asked == [1])
    }

    @Test("a seat's drag of a zoomed window's right edge in the edge's reach resizes it")
    func zoomedEdge() async throws {
        // Given
        placing()
        open(1)
        desktop.sit("s1", name: "Ann")
        desktop.reducedMotion = false
        _ = try await desktop.entered("s1", byRef("down", "w1.zoom"))
        _ = try await desktop.entered("s1", byRef("up", "w1.zoom"))
        let zoomed = try #require(desktop.windowsNow("s1").first).frame
        let edge = Point(x: zoomed.x + zoomed.width + 4, y: zoomed.y + zoomed.height / 2)
        // When
        _ = try await desktop.entered("s1", pointer("down", at: edge))
        _ = try await desktop.entered("s1", pointer("move", at: Point(x: edge.x - 100, y: edge.y)))
        _ = try await desktop.entered("s1", pointer("up", at: Point(x: edge.x - 100, y: edge.y)))
        // Then
        let frame = try #require(desktop.windowsNow("s1").first).frame
        #expect(frame == Rect(x: zoomed.x, y: zoomed.y, width: zoomed.width - 100, height: zoomed.height))
    }

    @Test("a press at a ref goes to the middle of the part it names, and a ref that names nothing is refused GONE")
    func atRef() async throws {
        // Given
        var asked: [Int] = []
        desktop.onCloseAsked = { id in asked.append(id) }
        placing()
        open(1)
        desktop.sit("s1", name: "Ann")
        let frame = try #require(desktop.windowsNow("s1").first).frame
        let close = try #require(Layout.buttonsOf().first { $0.button == .close }).rect
        // When
        let down = try await desktop.entered("s1", byRef("down", "w1.close"))
        _ = try await desktop.entered("s1", byRef("up", "w1.close"))
        // Then
        let x = (frame.x + close.x + close.width / 2).rounded()
        let y = (frame.y + close.y + close.height / 2).rounded()
        #expect(down["at"] == .object(["x": .number(x), "y": .number(y)]), "\(down)")
        #expect(down["over"] == .number(1))
        #expect(asked == [1])
        await #expect(throws: CallError("nothing read here has that ref", kind: "GONE", stage: "call")) {
            try await desktop.entered("s1", byRef("down", "w9.close"))
        }
    }

    @Test("a press at a ref of a window another covers in the seat's order brings it in front first; a move does not")
    func coveredRef() async throws {
        // Given
        placing()
        for id in [1, 2] { open(id) }
        desktop.sit("s1", name: "Ann")
        let frames = desktop.windowsNow("s1").map(\.frame)
        desktop.move(2, by: Point(x: frames[0].x - frames[1].x, y: frames[0].y - frames[1].y), seat: "s1")
        desktop.pressed(by: "s1", 2)
        try #require(desktop.windowsNow("s1").map(\.frame).allSatisfy { $0 == frames[0] })
        // When
        let moved = try await desktop.entered("s1", byRef("move", "w1.bar"))
        let down = try await desktop.entered("s1", byRef("down", "w1.bar"))
        // Then
        #expect(moved["over"] == .number(2), "a move with no button held reaches what lies there: \(moved)")
        #expect(down["over"] == .number(1) && down["key"] == .bool(true), "\(down)")
    }

    @Test("a seat's events keep their order: one that enters while one at a ref is placed waits its turn")
    func order() async throws {
        // Given
        open(1)
        desktop.sit("s1", name: "Ann")
        let frame = try #require(desktop.windowsNow("s1").first).frame
        let point = Point(x: frame.x + 100, y: frame.y + 100)
        desktop.place = { _, _ in
            await Task.yield()
            return (point, 1)
        }
        // When
        let down = Task { try await desktop.entered("s1", byRef("down", "1.2")) }
        await Task.yield()
        let up = try await desktop.entered("s1", pointer("up", at: point))
        _ = try await down.value
        // Then
        #expect(up["over"] == .number(1), "the let go found the press the ref placed")
    }

    // MARK: - Private
    private func pointer(_ type: String, at point: Point) -> [JSONName: JSONValue] {
        var event: [JSONName: JSONValue] = [
            "event": .string("pointer"),
            "type": .string(type),
            "x": .number(point.x),
            "y": .number(point.y)
        ]
        if type == "move" {
            event["buttons"] = .array([.number(0)])
        } else {
            event["button"] = .number(0)
            event["count"] = .number(1)
        }
        return event
    }

    private func byRef(_ type: String, _ ref: String) -> [JSONName: JSONValue] {
        ["event": .string("pointer"), "type": .string(type), "ref": .string(ref)]
    }

    // Refs placed by a reading of the desktop.
    private func placing() {
        let read = Read(desktop: desktop, pages: PageRead(), shown: { _ in false }) { [:] }
        desktop.place = { seat, ref in try await read.place(seat, ref) }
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
