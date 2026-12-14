//
//  ReadTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/5/26.
//

import AppKit
import Foundation
import Testing
import Deck
import DeckitSystem
import DeckitWeb
@testable import DeckitShell

// What a seat reads of the desktop changing: the lines since a mark, and the mark told once a frame.
@Suite("Read")
@MainActor
struct ReadTests {
    // A window's content whose reader answers its outline of one line, and the changes since a count as that line
    // reading otherwise, keeping each changes call it is asked.
    private final class Content: OverlaySurface, ReadPage {
        let view = NSView()
        var inputRegion: [CGRect]?
        var isClosed = false
        private(set) var asked: [String] = []

        func close() {
            isClosed = true
        }

        func reader(_ call: String) async -> JSONValue? {
            let fields: [JSONName: JSONValue] = [
                "depth": .number(0),
                "role": .string("textbox"),
                "name": .string("Line"),
                "states": .array([]),
                "number": .number(2)
            ]
            let line: JSONValue = .object(fields)
            guard call.hasPrefix("changes(") else {
                return .object([
                    "key": .string("k"),
                    "count": .number(1),
                    "width": .number(200),
                    "height": .number(172),
                    "lines": .array([line]),
                    "line": line
                ])
            }
            asked.append(call)
            let changed: JSONValue = .object(fields.merging(["kind": .string("~")]) { one, _ in one })
            return .object(["from": .number(1), "count": .number(300), "entries": .array([changed])])
        }
    }

    // MARK: - Property
    private let desktop = Desktop(
        stage: RecordingStage(),
        machine: RecordingMachine(),
        overlay: Overlay { _, _, _ in false },
        state: KeptState(folder: "shell")
    )

    // MARK: - Test
    @Test("the lines that read otherwise since a mark are told, a new one as new, and what went by its ref")
    func changes() async throws {
        // Given
        let read = Read(desktop: desktop, pages: PageRead(), shown: { _ in false }) { [:] }
        open(1)
        desktop.sit("s1", name: "Ann")
        let first = try await text(read, since: nil)
        // When
        open(2)
        let opened = try await text(read, since: first.mark)
        desktop.leave("s1")
        let left = try await text(read, since: opened.mark)
        // Then
        #expect(first.text == "changes \(first.mark) to \(first.mark)", "no mark: the mark now and nothing")
        let lines = opened.text.split(separator: "\n").map(String.init)
        #expect(lines.first == "changes \(first.mark) to \(opened.mark)")
        #expect(lines.contains { $0.hasPrefix("+ window w2 ") }, "\(lines)")
        #expect(!lines.contains { $0.hasPrefix("+ seat s1") || $0.hasPrefix("~ seat s1") }, "\(lines)")
        #expect(left.text.split(separator: "\n").contains("- s1"), "\(left.text)")
    }

    @Test("what changed since the mark now is nothing where nothing did")
    func quiet() async throws {
        // Given
        let read = Read(desktop: desktop, pages: PageRead(), shown: { _ in false }) { [:] }
        open(1)
        let now = try await text(read, since: nil)
        // When
        let quiet = try await text(read, since: now.mark)
        // Then
        #expect(quiet.text == "changes \(now.mark) to \(now.mark)")
    }

    @Test("a mark the desktop never had is refused STALE, and one below 0 as no count")
    func stale() async throws {
        // Given
        let read = Read(desktop: desktop, pages: PageRead(), shown: { _ in false }) { [:] }
        let now = try await text(read, since: nil)
        // Then
        await #expect(throws: CallError("the desktop never had the mark \(now.mark + 5): read again", kind: "STALE",
                                        stage: "call")) {
            _ = try await read.answer(Desktop.local, ["of": .string("changes"), "since": .number(Double(now.mark + 5))])
        }
        await #expect(throws: CallError("since is a count, an integer of 0 or more", kind: "INVALID_ARGUMENT",
                                        stage: "call")) {
            _ = try await read.answer(Desktop.local, ["of": .string("changes"), "since": .number(-1)])
        }
    }

    @Test("what changed since a mark older than the marks a document keeps is since the count it was first read at")
    func old() async throws {
        // Given
        let pages = PageRead()
        let read = Read(desktop: desktop, pages: pages, shown: { page in desktop.shows(page) }) { [:] }
        let content = Content()
        open(1)
        desktop.setContent(1, content)
        pages.told(content, key: "k", count: 1)
        let before = try await text(read, since: nil)
        for count in 2 ... Read.kept + 44 { pages.told(content, key: "k", count: count) }
        // When
        let changes = try await text(read, since: before.mark)
        // Then
        #expect(changes.mark - before.mark >= Read.kept + 43, "a mark for each change")
        #expect(content.asked == ["changes(\"k\", 1)"], "asked since the count it was first read at")
        #expect(changes.text.split(separator: "\n").dropFirst().map { $0.hasPrefix("~ textbox \"Line\"") } == [true])
    }

    @Test("the seats are told the mark at most once a frame, never twice for one mark")
    func told() async throws {
        // Given
        let read = Read(desktop: desktop, pages: PageRead(), shown: { _ in false }) { [:] }
        var marks: [Int] = []
        read.tell = { mark in marks.append(mark) }
        // When
        read.raise()
        read.raise()
        try await waited { marks.count == 1 }
        read.raise()
        try await waited { marks.count == 2 }
        try await Task.sleep(for: .milliseconds(50))
        // Then
        #expect(marks == [2, 3])
    }

    @Test("a picture is of the desktop in the seat's order, of one window alone, or of what a ref names")
    func picture() async throws {
        // Given
        let stage = RecordingStage()
        let desktop = Desktop(
            stage: stage,
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell")
        )
        let read = Read(desktop: desktop, pages: PageRead(), shown: { _ in false }) { [:] }
        desktop.open(1, mod: "mod-a", name: "w1", page: nil, size: Size(width: 720, height: 480),
                     minimum: Size(width: 0, height: 0), bar: Layout.Bar(), title: "w1", activates: true)
        let frame = try #require(desktop.windowRead(1, for: Desktop.local)?.frame)
        let close = try #require(read.partOf("w1.close", for: Desktop.local)?.rect)
        // When
        let whole = try await read.answer(Desktop.local, ["of": .string("picture"), "scale": .number(2)])
        let one = try await read.answer(Desktop.local, ["of": .string("picture"), "window": .string("w1")])
        let part = try await read.answer(Desktop.local, ["of": .string("picture"), "ref": .string("w1.close")])
        // Then
        #expect(whole["width"]?.finite == 2560 && whole["height"]?.finite == 1600 && whole["at"]?["x"]?.finite == 0)
        #expect(one["width"]?.finite == frame.width && one["at"]?["x"]?.finite == frame.x)
        #expect(part["width"]?.finite == close.width.rounded() && part["at"]?["y"]?.finite == close.y)
        #expect(whole["png"]?.string.flatMap { Data(base64Encoded: $0) } != nil)
        let pages = stage.pictures.map { picture in
            picture.layers.compactMap { layer -> ObjectIdentifier? in
                guard case let .page(page, _, _, _, _, _) = layer else { return nil }
                return ObjectIdentifier(page)
            }
        }
        #expect(pages.count == 3 && !pages[1].isEmpty && pages[1] == pages[2], "\(pages)")
        for query: [JSONName: JSONValue] in [
            ["of": .string("picture"), "window": .string("w1"), "ref": .string("w1.close")],
            ["of": .string("picture"), "scale": .number(5)]
        ] {
            await #expect(throws: CallError("a picture is of one thing, at up to 4 pixels a point",
                                            kind: "INVALID_ARGUMENT", stage: "call")) {
                _ = try await read.answer(Desktop.local, query)
            }
        }
    }

    // MARK: - Private
    // Waits frame by frame, a second at most, until `done`.
    private func waited(_ done: () -> Bool) async throws {
        for _ in 0 ..< 60 where !done() { try await Task.sleep(for: .milliseconds(16)) }
    }

    private func text(_ read: Read, since: Int?) async throws -> (text: String, mark: Int) {
        var query: [JSONName: JSONValue] = ["of": .string("changes")]
        if let since { query["since"] = .number(Double(since)) }
        let answer = try await read.answer(Desktop.local, query)
        return (answer["text"]?.string ?? "", Int(answer["mark"]?.finite ?? -1))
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
