//
//  PageRead.swift
//  DeckitShell
//
//  Created by JSilver on 12/5/26.
//

import Foundation
import Deck
import DeckitSystem
import DeckitWeb

// How a page is read, asked of the reader each of its documents runs: the answers as plain data, close to the lines
// they are told as. A document has a number, counted up across pages as a page's reader is first heard or answers, so
// a new document in the same page has another; an element's ref is `<document>.<n>`, `n` the reader's number for it,
// the same while the element is in its document. What is asked of an element that is gone, of a document the page
// shows no more, or of a page that is closed, is refused with the kind `GONE`; changes asked since a count the document
// never had, with `STALE`.
@MainActor
final class PageRead {
    // A count a document's reader sealed.
    struct Heard {
        let page: any ReadPage
        let document: Int
        let count: Int
    }

    // The document a page's reader last answered from.
    private final class Document {
        let key: String
        let number: Int

        init(key: String, number: Int) {
            self.key = key
            self.number = number
        }
    }

    // MARK: - Property
    private let documents = NSMapTable<AnyObject, Document>(keyOptions: .weakMemory, valueOptions: .strongMemory)
    private var hearing: [(id: Int, handler: @MainActor (Heard) -> Void)] = []
    private var listened = 0
    private var last = 0

    // MARK: - Initializer
    // MARK: - Public
    // The page's document as lines, top to bottom: `{ document, count, width, height, lines }`, `count` the reader's
    // count the answer is at, `width` and `height` the page's, and each line `{ depth, role, name, length, states,
    // items, inView, below, ref }`: `name` cut to `text` characters with its whole `length` where it was cut, `states`
    // words as they are told, `items` and `inView` the items it holds and how many of them are listed or in view,
    // `below` the elements under a line at the deepest level. `knobs`: `depth` (30), `roles` (all), only lines of these
    // roles and those that hold them, `all` (false), the whole document and not what is in view, `items` (30), the
    // items of one container listed, `text` (80).
    func outline(_ page: any ReadPage, _ knobs: JSONValue = .object([:])) async throws -> JSONValue {
        let answer = try await ask(page, "outline(\(Self.text(knobs)))")
        let document = numberOf(page, answer["key"]?.string ?? "")
        return .object([
            "document": .number(Double(document)),
            "count": answer["count"] ?? .null,
            "width": answer["width"] ?? .null,
            "height": answer["height"] ?? .null,
            "lines": Self.withRefs(document, answer["lines"])
        ])
    }

    // What is under one ref: `{ document, count, line, rect, scroll, lines, more, selection, caret, selected }`: its
    // own line, its rect in the page, `{ top, height, left, width }` where it scrolls, the lines under it, text too,
    // `more` the lines left out, `selection` in a field's value or in editable content, and, while it has its
    // document's focus, `caret` and `selected`, the rects its caret and what is selected in it are drawn at. `knobs` as
    // of `outline`, `text` 200, and `lines`, the text lines listed, those in view where it is not given.
    func node(_ page: any ReadPage, _ ref: String, _ knobs: JSONValue = .object([:])) async throws -> JSONValue {
        let (document, number, key) = try named(page, ref)
        let answer = try await ask(page, "node(\(Self.text(.string(key))), \(number), \(Self.text(knobs)))")
        guard case var .object(members) = answer else { throw Self.refusal("GONE") }
        members["key"] = nil
        members["document"] = .number(Double(document))
        members["line"] = Self.withRef(document, answer["line"] ?? .null)
        members["lines"] = Self.withRefs(document, answer["lines"])
        return .object(members)
    }

    // What reads otherwise in one document since the count `since` of `document`, as an answer carried them:
    // `{ document, from, count, entries }`, each entry `{ kind: "~", ...line }`, a line as it reads now,
    // `{ kind: "+", ...line }`, one the reading did not have at `since`, or `{ kind: "-", ref }`, an element gone. A
    // line out of sight has the state `not in view`.
    func changes(_ page: any ReadPage, document: Int, since: Int) async throws -> JSONValue {
        guard let held = documents.object(forKey: page), held.number == document else { throw Self.refusal("GONE") }
        let answer = try await ask(page, "changes(\(Self.text(.string(held.key))), \(since))")
        return .object([
            "document": .number(Double(held.number)),
            "from": answer["from"] ?? .null,
            "count": answer["count"] ?? .null,
            "entries": Self.withRefs(held.number, answer["entries"])
        ])
    }

    // The rect of what a ref names, in its page, once it is scrolled into view: `{ x, y, width, height }`.
    func place(_ page: any ReadPage, _ ref: String) async throws -> JSONValue {
        let (_, number, key) = try named(page, ref)
        return try await ask(page, "place(\(Self.text(.string(key))), \(number))")["rect"] ?? .null
    }

    // Each count a document's reader seals, as what it shows changes, at most once a frame. Answers its off.
    func listen(_ handler: @escaping @MainActor (Heard) -> Void) -> @MainActor () -> Void {
        listened += 1
        let id = listened
        hearing.append((id, handler))
        return { [weak self] in self?.hearing.removeAll { $0.id == id } }
    }

    // The reader of the page's document `key` sealed `count`.
    func told(_ page: any ReadPage, key: String, count: Int) {
        let heard = Heard(page: page, document: numberOf(page, key), count: count)
        for (_, handler) in hearing { handler(heard) }
    }

    // MARK: - Private
    // The reader's answer in the page's document, refused where there is none or it refuses.
    private func ask(_ page: any ReadPage, _ call: String) async throws -> JSONValue {
        guard !page.isClosed, let answer = await page.reader(call), answer != .null else {
            throw Self.refusal("GONE")
        }
        if let error = answer["error"]?.string { throw Self.refusal(error) }
        return answer
    }

    // The number of the page's document whose reader has `key`, counted the first time it is heard.
    private func numberOf(_ page: any ReadPage, _ key: String) -> Int {
        if let held = documents.object(forKey: page), held.key == key { return held.number }
        last += 1
        documents.setObject(Document(key: key, number: last), forKey: page)
        return last
    }

    // What a ref names, where its document is the one the page shows.
    private func named(_ page: any ReadPage, _ ref: String) throws -> (document: Int, number: Int, key: String) {
        guard let match = ref.wholeMatch(of: /([0-9]+)\.([0-9]+)/),
            let document = Int(match.1), let number = Int(match.2),
            let held = documents.object(forKey: page), held.number == document
        else { throw Self.refusal("GONE") }
        return (held.number, number, held.key)
    }

    // A line with the reader's `number` for its element as the ref `<document>.<number>`.
    private static func withRef(_ document: Int, _ line: JSONValue) -> JSONValue {
        guard case var .object(members) = line else { return line }
        if let number = members.removeValue(forKey: "number")?.finite {
            members["ref"] = .string("\(document).\(Int(number))")
        }
        return .object(members)
    }

    private static func withRefs(_ document: Int, _ lines: JSONValue?) -> JSONValue {
        guard case let .array(lines)? = lines else { return .array([]) }
        return .array(lines.map { line in withRef(document, line) })
    }

    private static func refusal(_ kind: String) -> CallError {
        let message = kind == "STALE" ? "the document never had that count" : "nothing to read there"
        return CallError("[deckit] \(message)", kind: kind)
    }

    private static func text(_ value: JSONValue) -> String {
        String(decoding: (try? JSONWriter().write(value)) ?? Data("null".utf8), as: UTF8.self)
    }
}
