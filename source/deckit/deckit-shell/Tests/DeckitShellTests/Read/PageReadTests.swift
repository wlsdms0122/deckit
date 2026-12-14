//
//  PageReadTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/5/26.
//

import Foundation
import Testing
import Deck
import DeckitSystem
import DeckitWeb
@testable import DeckitShell

// How a page is read, over a stand-in page whose reader answers each call as the test sets it.
@Suite("Page read")
@MainActor
struct PageReadTests {
    // A page whose reader answers `answer(call)`, each call kept.
    private final class Reading: ReadPage {
        var isClosed = false
        var answer: (String) -> JSONValue?
        private(set) var calls: [String] = []

        init(_ answer: @escaping (String) -> JSONValue? = { _ in nil }) {
            self.answer = answer
        }

        func reader(_ call: String) async -> JSONValue? {
            calls.append(call)
            return answer(call)
        }
    }

    // MARK: - Property
    private static let gone = CallError("[deckit] nothing to read there", kind: "GONE")
    private static let stale = CallError("[deckit] the document never had that count", kind: "STALE")

    // MARK: - Test
    @Test("a document is numbered as it is first heard or answers, one count across pages, a new key a new number")
    func numbering() async throws {
        // Given
        let read = PageRead()
        let (one, two) = (Reading(), Reading({ _ in Self.outline(key: "c", lines: []) }))
        var heard: [Int] = []
        let off = read.listen { told in heard.append(told.document) }

        // When
        read.told(one, key: "a", count: 1)
        read.told(two, key: "b", count: 1)
        read.told(one, key: "a", count: 2)
        let answered = try await read.outline(two)
        off()
        read.told(one, key: "d", count: 1)
        two.answer = { _ in Self.outline(key: "e", lines: []) }
        let again = try await read.outline(two)

        // Then
        #expect(heard == [1, 2, 1], "a page's document keeps its number while its reader's key is the same")
        #expect(answered["document"] == .number(3), "a new key in the same page is a new number, counted on")
        #expect(again["document"] == .number(5), "a document is counted as it is heard, though none listens")
    }

    @Test("an element's ref is its document and the reader's number for it, asked by its document's key")
    func refs() async throws {
        // Given
        let read = PageRead()
        let line: JSONValue = .object(["role": .string("button"), "number": .number(4)])
        let text: JSONValue = .object(["role": .string("text")])
        let page = Reading { call in
            if call.hasPrefix("outline") { return Self.outline(key: "k", lines: [line, text]) }
            if call.hasPrefix("node") {
                return .object([
                    "key": .string("k"), "count": .number(2), "line": line, "lines": .array([text]),
                    "rect": .object(["x": .number(1)])
                ])
            }
            if call.hasPrefix("changes") {
                return .object([
                    "from": .number(1), "count": .number(2),
                    "entries": .array([.object(["kind": .string("-"), "number": .number(7)])])
                ])
            }
            return .object(["rect": .object(["x": .number(3)])])
        }

        // When
        let outline = try await read.outline(page, .object(["depth": .number(2)]))
        let node = try await read.node(page, "1.4")
        let changes = try await read.changes(page, document: 1, since: 1)
        let place = try await read.place(page, "1.4")

        // Then
        #expect(outline["lines"] == .array([
            .object(["role": .string("button"), "ref": .string("1.4")]), text
        ]), "a line has the ref of its element, and none where the reader numbered none")
        #expect(node == .object([
            "document": .number(1), "count": .number(2), "rect": .object(["x": .number(1)]),
            "line": .object(["role": .string("button"), "ref": .string("1.4")]), "lines": .array([text])
        ]), "a node is told by its ref, its line and the lines under it with their refs")
        #expect(changes == .object([
            "document": .number(1), "from": .number(1), "count": .number(2),
            "entries": .array([.object(["kind": .string("-"), "ref": .string("1.7")])])
        ]), "changes are told with the refs of their elements")
        #expect(place == .object(["x": .number(3)]), "a place is the rect the reader answers")
        #expect(page.calls == [
            #"outline({"depth":2})"#, #"node("k", 4, {})"#, #"changes("k", 1)"#, #"place("k", 4)"#
        ], "the reader is asked by its document's key and the element's number")
    }

    @Test("a closed page, a document the page shows no more and a page that answers nothing are refused GONE")
    func gone() async throws {
        // Given
        let read = PageRead()
        let page = Reading { _ in Self.outline(key: "k", lines: []) }
        _ = try await read.outline(page)

        // When
        let unknown = await Self.refusal { try await read.node(page, "2.1") }
        let malformed = await Self.refusal { try await read.place(page, "1.x") }
        let otherDocument = await Self.refusal { try await read.changes(page, document: 2, since: 0) }
        page.answer = { _ in nil }
        let none = await Self.refusal { try await read.outline(page) }
        page.isClosed = true
        page.answer = { _ in Self.outline(key: "k", lines: []) }
        let closed = await Self.refusal { try await read.outline(page) }

        // Then
        #expect(unknown == Self.gone, "a ref of a document the page shows no more is GONE")
        #expect(malformed == Self.gone, "a ref that names no element is GONE")
        #expect(otherDocument == Self.gone, "changes of a document the page shows no more are GONE")
        #expect(none == Self.gone, "a page whose reader answers nothing is GONE")
        #expect(closed == Self.gone, "a closed page is GONE")
        #expect(page.calls.count == 2, "a ref that names nothing and a closed page are not asked")
    }

    @Test("a reader's refusal is passed through by its code")
    func stale() async throws {
        // Given
        let read = PageRead()
        let page = Reading { _ in Self.outline(key: "k", lines: []) }
        _ = try await read.outline(page)
        page.answer = { _ in .object(["error": .string("STALE")]) }

        // When
        let refused = await Self.refusal { try await read.changes(page, document: 1, since: 9) }

        // Then
        #expect(refused == Self.stale, "changes since a count the document never had are STALE")
    }

    // MARK: - Private
    private static func outline(key: String, lines: [JSONValue]) -> JSONValue {
        .object([
            "key": .string(key), "count": .number(1), "width": .number(400), "height": .number(300),
            "lines": .array(lines)
        ])
    }

    private static func refusal(_ asked: () async throws -> JSONValue) async -> CallError? {
        do {
            _ = try await asked()
            return nil
        } catch {
            return error as? CallError
        }
    }
}
