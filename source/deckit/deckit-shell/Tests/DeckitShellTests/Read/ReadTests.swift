//
//  ReadTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/5/26.
//

import Testing
import Deck
import DeckitSystem
@testable import DeckitShell

// What a seat reads of the desktop changing: the lines since a mark, and the mark told once a frame.
@Suite("Read")
@MainActor
struct ReadTests {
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
