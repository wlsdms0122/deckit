//
//  FrameTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Testing
import DeckitSystem
@testable import DeckitShell

// Each normal window's frame and buttons on the stage, and the person's hand on them, through the desktop's calls and
// through the frame's own view in a host window off screen.
@Suite("Frame")
@MainActor
struct FrameTests {
    // MARK: - Property
    private let stage = RecordingStage()
    private let desktop: Desktop

    // MARK: - Initializer
    init() {
        desktop = Desktop(
            stage: stage,
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell")
        )
    }

    // MARK: - Test
    @Test("a window's frame is laid under its content, taking a press on the window and its edges, its buttons over")
    func laid() {
        // Given
        let content = DesktopTests.Page()
        // When
        open(1)
        desktop.setContent(1, content)
        // Then
        let laid = stage.laid.compactMap { layer -> String? in
            guard case let .page(page, rect, _, input, _, _) = layer else { return nil }
            let name = page is WindowFrame ? "frame" : page is WindowButtons ? "buttons" : "content"
            return "\(name) \(Int(rect.x)),\(Int(rect.y)),\(Int(rect.width)),\(Int(rect.height)) \(input?.count ?? -1)"
        }
        #expect(
            laid == ["frame 232,59,816,576 9", "content 280,155,720,432 -1", "buttons 280,107,70,30 3"],
            "a window's frame is laid under its content, taking a press on the window and its edges, its buttons over"
        )
    }

    @Test("the hand moves a window by its title bar, resizes it by an edge, and zooms it with a double click")
    func moved() {
        // Given
        open(1)
        // When
        desktop.move(1, by: Point(x: -100, y: 50))
        let moved = frame(1)
        desktop.resize(1, edge: .bottomRight, by: Point(x: 30, y: 20))
        let resized = frame(1)
        desktop.doubleClick(1)
        // Then
        #expect(
            [moved, resized, frame(1)] == [
                Rect(x: 180, y: 157, width: 720, height: 480),
                Rect(x: 180, y: 157, width: 750, height: 500),
                Rect(x: 8, y: 8, width: 1264, height: 784)
            ],
            "the hand moves a window by its title bar, resizes it by an edge, and zooms it with a double click"
        )
    }

    @Test("a window's content and its buttons are cut to the rounded corners of its frame")
    func cut() {
        // Given
        let content = DesktopTests.Page()

        // When
        open(1)
        desktop.setContent(1, content)

        // Then
        let cut = stage.laid.compactMap { layer -> Double? in
            guard case let .page(page, _, clip, _, _, _) = layer, !(page is WindowFrame) else { return nil }
            return clip?.cornerRadius ?? 0
        }
        #expect(
            cut == [Layout.radius, Layout.radius],
            "a window's content and its buttons are cut to the rounded corners of its frame"
        )
    }

    @Test("a corner's reach dragged resizes the window before the let go, and each edge and corner has a reach")
    func resizedLive() throws {
        // Given
        open(1)
        let frame = try #require(stage.laid.lazy.compactMap { layer -> WindowFrame? in
            guard case let .page(page as WindowFrame, _, _, _, _, _) = layer else { return nil }
            return page
        }.first)
        let corner = try #require(frame.reaches.first { $0.edge == .bottomRight }?.rect)
        let at = Point(x: corner.x + corner.width / 2, y: corner.y + corner.height / 2)
        let to = Point(x: at.x + 30, y: at.y + 20)

        // When
        frame.pointed("down", at: at, count: 1, by: Desktop.local)
        frame.pointed("move", at: to, count: 1, by: Desktop.local)
        let dragged = self.frame(1)
        frame.pointed("up", at: to, count: 1, by: Desktop.local)

        // Then
        let resized = Rect(x: 280, y: 107, width: 750, height: 500)
        #expect(
            [dragged, self.frame(1)] == [resized, resized]
                && Set(frame.reaches.map(\.edge)) == Set(Layout.Edge.allCases),
            "a corner's reach dragged resizes the window before the let go, and each edge and corner has a reach"
        )
    }

    @Test("a title bar dragged moves the window before the let go")
    func movedLive() throws {
        // Given
        open(1)
        let frame = try #require(stage.laid.lazy.compactMap { layer -> WindowFrame? in
            guard case let .page(page as WindowFrame, _, _, _, _, _) = layer else { return nil }
            return page
        }.first)
        let bar = Layout.titleBarOf(self.frame(1))
        let at = Point(x: bar.x + bar.width / 2, y: bar.y + bar.height / 2)
        let to = Point(x: at.x - 40, y: at.y + 30)

        // When
        frame.pointed("down", at: at, count: 1, by: Desktop.local)
        frame.pointed("move", at: to, count: 1, by: Desktop.local)
        let dragged = self.frame(1)
        frame.pointed("up", at: to, count: 1, by: Desktop.local)

        // Then
        let moved = Rect(x: 240, y: 137, width: 720, height: 480)
        #expect(
            [dragged, self.frame(1)] == [moved, moved],
            "a title bar dragged moves the window before the let go"
        )
    }

    @Test("a window dragged to a side of the desktop takes that half, and leaves it at its frame as it moves again")
    func tiled() {
        // Given
        open(1)
        // When
        desktop.move(1, by: Point(x: -640, y: 0))
        let tiled = frame(1)
        desktop.move(1, by: Point(x: 300, y: 0))
        // Then
        #expect(
            tiled == Rect(x: 8, y: 8, width: 628, height: 784) && frame(1).size == Size(width: 720, height: 480),
            "a window dragged to a side of the desktop takes that half, and leaves it at its frame as it moves again"
        )
    }

    @Test("a click of close asks to close the window, minimize minimizes it, and a button that does not act does not")
    func buttons() {
        // Given
        var asked: [Int] = []
        desktop.onCloseAsked = { asked.append($0) }
        open(1)
        open(2, bar: Layout.Bar(enabled: [.close: false, .zoom: false]))
        // When
        desktop.click(2, .close)
        desktop.resize(2, edge: .right, by: Point(x: 40, y: 0))
        desktop.click(1, .close)
        desktop.click(1, .minimize)
        // Then
        #expect(
            asked == [1] && desktop.windowsNow().map(\.minimized) == [false, true]
                && frame(2).size == Size(width: 720, height: 480),
            "a click of close asks to close the window, minimize minimizes it, and a button that does not act does not"
        )
    }

    @Test(
        "a drag of the title bar the frame draws, in a host window off screen, moves the window",
        .timeLimit(.minutes(1))
    )
    func dragged() throws {
        // Given
        let stage = Stage()
        let host = HostWindow(kind: .titled, size: CGSize(width: 1280, height: 800), title: "Host", activates: false)
        host.frame = CGRect(origin: CGPoint(x: -10000, y: -10000), size: host.frame.size)
        host.hide()
        stage.place(in: host)
        let desktop = Desktop(
            stage: stage,
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell")
        )
        open(1, on: desktop)
        let view = try #require(stage.laid.lazy.compactMap { layer -> NSView? in
            guard case let .page(page as WindowFrame, _, _, _, _, _) = layer else { return nil }
            return page.view
        }.first)
        let bar = view.convert(CGPoint(x: Layout.shadow + 360, y: Layout.shadow + 24), to: nil)

        // When
        view.mouseDown(with: try Self.mouse(.leftMouseDown, at: bar))
        view.mouseUp(with: try Self.mouse(.leftMouseUp, at: CGPoint(x: bar.x + 40, y: bar.y - 30)))
        stage.close()
        host.close()

        // Then
        #expect(
            desktop.windowsNow().first?.frame == Rect(x: 320, y: 137, width: 720, height: 480),
            "a drag of the title bar the frame draws, in a host window off screen, moves the window"
        )
    }

    // MARK: - Private
    private func open(_ id: Int, on desktop: Desktop? = nil, bar: Layout.Bar = Layout.Bar()) {
        (desktop ?? self.desktop).open(
            id,
            mod: "mod-a",
            name: "main",
            page: nil,
            size: Size(width: 720, height: 480),
            minimum: Size(width: 0, height: 0),
            bar: bar,
            title: "main",
            activates: true
        )
    }

    private func frame(_ id: Int) -> Rect {
        desktop.windowsNow().first { $0.id == id }?.frame ?? Rect(x: 0, y: 0, width: 0, height: 0)
    }

    private static func mouse(_ type: NSEvent.EventType, at point: CGPoint) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: type,
            location: point,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            eventNumber: 0,
            clickCount: 1,
            pressure: 1
        ))
    }
}
