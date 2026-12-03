//
//  ReadingTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
@testable import DeckitShell

// The reading's grammar, from cli/test/desktop.js's readingChecks: no check there drives reading.js alone, so each
// `#expect` gives the model the content one of its checks reads and expects its lines, named as it.
@Suite("Reading")
struct ReadingTests {
    // MARK: - Property
    private let first = Reading.Window(
        kind: "window",
        id: "w1",
        title: "A",
        mod: "a",
        frame: Rect(x: 100, y: 300, width: 200, height: 200),
        key: ["s1"]
    )
    private let second = Reading.Window(
        kind: "window",
        id: "w2",
        title: "Second",
        mod: "a",
        frame: Rect(x: 500, y: 252, width: 200, height: 200),
        key: ["local"]
    )
    private let line = Reading.Element(role: "textbox", name: "Line", states: ["focused s1", "text 5"], ref: "1.2")

    // MARK: - Test
    @Test("a seat reads the desktop: the seats and the windows in its order")
    func desktop() {
        // Given
        let desktop = Reading.Desktop(
            size: Size(width: 1200, height: 800),
            mark: 7,
            seats: [
                Reading.Seat(id: "local", name: "Local", colour: "blue", key: "w2"),
                Reading.Seat(id: "s1", name: "s1", colour: "green", at: Point(x: 200, y: 400), key: "w1", you: true)
            ],
            windows: [first, second],
            panels: []
        )

        // Then
        #expect(
            Reading.desktop(desktop) == """
                desktop 1200x800 mark 7
                seat local "Local" blue key w2
                seat s1 "s1" green at 200,400 key w1 (you)
                window w1 "A" a at 100,300 200x200 [key s1]
                window w2 "Second" a at 500,252 200x200 [key local]
                """,
            "a seat reads the desktop: the seats and the windows in its order"
        )
    }

    // a window reads as its parts and its documents, focused naming the seat, and the knobs reach the reader
    @Test("a window reads as its parts and its documents, focused naming the seat")
    func window() {
        // Given
        let outline = Reading.Outline(
            window: first,
            mark: 8,
            parts: [
                Reading.Element(role: "button", name: "Close", ref: "w1.close"),
                Reading.Element(role: "button", name: "Minimize", ref: "w1.minimize"),
                Reading.Element(role: "button", name: "Zoom", states: ["disabled"], ref: "w1.zoom"),
                Reading.Element(role: "titlebar", ref: "w1.bar")
            ],
            documents: [
                Reading.Document(
                    document: 1,
                    part: "content",
                    size: Size(width: 200, height: 172),
                    lines: [
                        Reading.Element(role: "toolbar", name: "Tools", items: 40, inView: 2, ref: "1.1"),
                        Reading.Element(
                            role: "textbox", name: "Line", states: ["focused s1", "text 5"], ref: "1.2", depth: 1
                        ),
                        Reading.Element(
                            role: "button", name: "A long na", length: 31, states: ["pressed"], ref: "1.3", depth: 1
                        ),
                        Reading.Element(role: "group", below: 12, ref: "1.4", depth: 1)
                    ]
                )
            ]
        )

        // Then
        #expect(
            Reading.window(outline) == """
                window w1 "A" a at 100,300 200x200 [key s1] mark 8
                  button "Close" w1.close
                  button "Minimize" w1.minimize
                  button "Zoom" [disabled] w1.zoom
                  titlebar w1.bar
                  document 1 content 200x172
                    toolbar "Tools" (40 items, 2 in view) 1.1
                      textbox "Line" [focused s1, text 5] 1.2
                      button "A long na…" (31) [pressed] 1.3
                      group (12 elements below) 1.4
                """,
            "a window reads as its parts and its documents, focused naming the seat, and the knobs reach the reader"
        )
    }

    // a node reads where it is on the desktop, its lines and its selection, a part of the shell as one line
    @Test("a node reads where it is on the desktop, its lines and its selection, a part of the shell as one line")
    func node() {
        // Given
        let node = Reading.Node(
            node: line,
            rect: Rect(x: 110, y: 320, width: 100, height: 30),
            scroll: Reading.Scroll(top: 0, height: 900),
            lines: [Reading.Element(role: "text", name: "hello", depth: 1)],
            more: 17,
            selection: .content(end: Reading.Selection.End(line: 1, column: 5), length: 0)
        )
        let part = Reading.Node(
            node: Reading.Element(role: "button", name: "Close", ref: "w1.close"),
            rect: Rect(x: 104, y: 308, width: 12, height: 12)
        )

        // Then
        #expect(
            Reading.node(node) == """
                textbox "Line" [focused s1, text 5] 1.2 at 110,320 100x30 scroll 0 of 900
                  text "hello"
                  ... 17 more
                  selection 1:5
                """ && Reading.node(part) == #"button "Close" w1.close at 104,308 12x12"#,
            "a node reads where it is on the desktop, its lines and its selection, a part of the shell as one line"
        )
    }

    // the lines of the desktop that read otherwise are told as the seat reads them, a new one as new; what went is
    // told by its ref
    @Test("the lines of the desktop that read otherwise are told as the seat reads them, a new one as new")
    func changes() {
        // Given
        let seats = [
            Reading.Seat(id: "local", name: "Local", colour: "blue", key: "w1"),
            Reading.Seat(id: "s2", name: "s2", colour: "orange")
        ]
        var keyed = first
        keyed.key = ["local", "s1"]
        var unkeyed = second
        unkeyed.key = nil

        // When
        let moved = Reading.changes(
            from: 9,
            to: 10,
            [
                Reading.Change(kind: "~", line: Reading.seatLine(seats[0])),
                Reading.Change(kind: "+", line: Reading.seatLine(seats[1])),
                Reading.Change(kind: "~", line: Reading.windowLine(keyed)),
                Reading.Change(kind: "~", line: Reading.windowLine(unkeyed))
            ]
        )
        let left = Reading.changes(from: 10, to: 11, [Reading.Change(kind: "-", line: "s2")])

        // Then
        #expect(
            moved == """
                changes 9 to 10
                ~ seat local "Local" blue key w1
                + seat s2 "s2" orange
                ~ window w1 "A" a at 100,300 200x200 [key local s1]
                ~ window w2 "Second" a at 500,252 200x200
                """ && left == "changes 10 to 11\n- s2",
            Comment(
                rawValue: "the lines of the desktop that read otherwise are told as the seat reads them, a new one as "
                    + "new; what went is told by its ref"
            )
        )
    }
}
