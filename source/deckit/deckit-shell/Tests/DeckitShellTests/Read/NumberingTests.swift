//
//  NumberingTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/5/26.
//

import AppKit
import Testing
import Deck
import DeckitSystem
@testable import DeckitShell

// How the documents a seat reads are numbered: in the order a reading first lists them, whichever page was heard or
// answered first.
@Suite("Numbering")
@MainActor
struct NumberingTests {
    // A window's content whose reader answers its outline of one line, after `delay`.
    private final class Content: StagePage, ReadPage {
        let view = NSView()
        var inputRegion: [CGRect]?
        var isClosed = false
        let delay: Duration

        init(delay: Duration = .zero) {
            self.delay = delay
        }

        func reader(_ call: String) async -> JSONValue? {
            try? await Task.sleep(for: delay)
            let line: JSONValue = .object([
                "depth": .number(0),
                "role": .string("textbox"),
                "name": .string("Line"),
                "states": .array([]),
                "number": .number(2)
            ])
            return .object([
                "key": .string("k"),
                "count": .number(1),
                "width": .number(200),
                "height": .number(172),
                "lines": .array([line])
            ])
        }
    }

    // MARK: - Test
    @Test(
        "a document is numbered as a reading first lists it, whichever page was heard or answered first, and keeps it",
        arguments: [true, false]
    )
    func listed(_ first: Bool) async throws {
        // Given
        let desktop = Desktop(
            stage: RecordingStage(),
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell")
        )
        let pages = PageRead()
        let read = Read(desktop: desktop, pages: pages, shown: { _ in false }) { [:] }
        let contents = [Content(delay: .milliseconds(20)), Content()]
        for (at, content) in contents.enumerated() {
            open(desktop, at + 1)
            desktop.setContent(at + 1, content)
        }
        for content in first ? contents : contents.reversed() { pages.told(content, key: "k", count: 1) }
        // When
        async let two = documentsOf(read, "w2")
        async let one = documentsOf(read, "w1")
        let both = try await [two, one]
        let again = try await documentsOf(read, "w2")
        // Then
        #expect(both == ["1 1.2", "2 2.2"])
        #expect(again == "1 1.2")
    }

    // MARK: - Private
    // Each document `window` reads, as its number and the ref of its first line.
    private func documentsOf(_ read: Read, _ window: String) async throws -> String {
        let query: [JSONName: JSONValue] = [
            "of": .string("window"), "window": .string(window), "format": .string("json")
        ]
        let answer = try await read.answer(Desktop.local, query)
        let documents = answer["data"]?["documents"]?.array ?? []
        return documents.map { document in
            let number = Int(document["document"]?.finite ?? -1)
            return "\(number) \(document["lines"]?.array?.first?["ref"]?.string ?? "")"
        }.joined(separator: ",")
    }

    private func open(_ desktop: Desktop, _ id: Int) {
        desktop.open(
            id,
            mod: "mod-a",
            name: "w\(id)",
            page: nil,
            size: Size(width: 200, height: 200),
            minimum: Size(width: 0, height: 0),
            bar: Layout.Bar(),
            title: "w\(id)",
            activates: true
        )
    }
}
