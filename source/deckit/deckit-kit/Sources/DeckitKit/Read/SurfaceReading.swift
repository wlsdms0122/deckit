//
//  SurfaceReading.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import Deck

// The reading of a surface's content, its marked parts, answered as a page's reader answers: `outline`, `node`,
// `changes` and `place`, by a call's text. `key` names this reading and `count` rises each time its parts change,
// each count told to `sealed`. A part's number is its ref's; a part gone answers `GONE`.
@MainActor
final class SurfaceReading {
    // MARK: - Property
    // The name of the coordinate space a surface's content is measured in, from its top left.
    static let space = "deckit-surface"

    let key = UUID().uuidString
    private(set) var count = 0
    private let size: () -> CGSize
    private let sealed: (String, Int) -> Void
    private var parts: [ReadPart] = []
    private var changed: [Int: Int] = [:] // the count each part last changed at, gone or not
    private var born: [Int: Int] = [:] // the count each part was first read at

    // MARK: - Initializer
    // `size`: the surface's size in points.
    init(size: @escaping () -> CGSize, sealed: @escaping (String, Int) -> Void) {
        self.size = size
        self.sealed = sealed
    }

    // MARK: - Public
    // The parts the content marks now: a count sealed where they read otherwise.
    func update(_ now: [ReadPart]) {
        guard now != parts else { return }
        count += 1
        let before = Self.byNumber(parts)
        let after = Self.byNumber(now)
        for part in now where before[part.number] != part {
            changed[part.number] = count
            if before[part.number] == nil, born[part.number] == nil { born[part.number] = count }
        }
        for number in before.keys where after[number] == nil { changed[number] = count }
        parts = now
        sealed(key, count)
    }

    // What the reader answers `call`, the text of one of its calls; nil for a call it has not.
    func answer(_ call: String) -> JSONValue? {
        guard let open = call.firstIndex(of: "("), call.hasSuffix(")") else { return nil }
        let inner = call[call.index(after: open) ..< call.index(before: call.endIndex)]
        guard case let .array(arguments)? = try? JSONValue(data: Data("[\(inner)]".utf8)) else { return nil }
        let first = arguments.first
        switch call[..<open] {
        case "outline":
            return outline(Self.knobs(first))

        case "node":
            guard let part = found(first, arguments.dropFirst().first) else { return refused("GONE") }
            return node(part, Self.knobs(arguments.dropFirst(2).first))

        case "changes":
            guard first == .string(key) else { return refused("GONE") }
            return changes(since: arguments.dropFirst().first)

        case "place":
            guard let part = found(first, arguments.dropFirst().first) else { return refused("GONE") }
            return .object(["key": .string(key), "count": .number(Double(count)), "rect": Self.rect(part.frame)])

        default:
            return nil
        }
    }

    // MARK: - Private
    private static func byNumber(_ parts: [ReadPart]) -> [Int: ReadPart] {
        Dictionary(parts.map { ($0.number, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private static func knobs(_ value: JSONValue?) -> [JSONName: JSONValue] {
        guard case let .object(members)? = value else { return [:] }
        return members
    }

    private static func rect(_ frame: CGRect) -> JSONValue {
        .object([
            "x": .number(Double(frame.minX)),
            "y": .number(Double(frame.minY)),
            "width": .number(Double(frame.width)),
            "height": .number(Double(frame.height))
        ])
    }

    // The part's line, its name cut to `text` characters with its whole `length` where it was cut.
    private static func line(_ part: ReadPart, text: Int, away: Bool = false) -> [JSONName: JSONValue] {
        let states = part.states + (away ? ["not in view"] : [])
        var line: [JSONName: JSONValue] = [
            "depth": .number(0),
            "role": .string(part.role),
            "name": .string(String(part.name.prefix(text))),
            "states": .array(states.map(JSONValue.string)),
            "number": .number(Double(part.number))
        ]
        if part.name.count > text { line["length"] = .number(Double(part.name.count)) }
        return line
    }

    private func refused(_ error: String) -> JSONValue {
        .object(["key": .string(key), "count": .number(Double(count)), "error": .string(error)])
    }

    // The part a ref of this reading names: its key and its number.
    private func found(_ asked: JSONValue?, _ number: JSONValue?) -> ReadPart? {
        guard asked == .string(key), case let .number(number)? = number else { return nil }
        return parts.first { $0.number == Int(number) }
    }

    private func shown(_ part: ReadPart) -> Bool {
        part.frame.intersects(CGRect(origin: .zero, size: size()))
    }

    private func outline(_ knobs: [JSONName: JSONValue]) -> JSONValue {
        var roles: Set<String>?
        if case let .array(names)? = knobs["roles"] {
            roles = Set(names.compactMap { name in
                guard case let .string(role) = name else { return nil }
                return role
            })
        }
        var text = 80
        if case let .number(number)? = knobs["text"] { text = Int(number) }
        let all = knobs["all"] == .bool(true)
        let lines = parts
            .filter { part in (all || shown(part)) && roles.map { $0.contains(part.role) } ?? true }
            .map { part in JSONValue.object(Self.line(part, text: text)) }
        let size = size()
        return .object([
            "key": .string(key),
            "count": .number(Double(count)),
            "width": .number(Double(size.width)),
            "height": .number(Double(size.height)),
            "lines": .array(lines)
        ])
    }

    private func node(_ part: ReadPart, _ knobs: [JSONName: JSONValue]) -> JSONValue {
        var text = 200
        if case let .number(number)? = knobs["text"] { text = Int(number) }
        return .object([
            "key": .string(key),
            "count": .number(Double(count)),
            "line": .object(Self.line(part, text: text)),
            "rect": Self.rect(part.frame),
            "lines": .array([])
        ])
    }

    // What reads otherwise since the count `since`: each part changed as it reads now (`~`), each read since (`+`),
    // after them, and each gone (`-`).
    private func changes(since value: JSONValue?) -> JSONValue {
        guard case let .number(number)? = value, number == number.rounded(), number >= 0, Int(number) <= count else {
            return refused("STALE")
        }
        let since = Int(number)
        let now = Self.byNumber(parts)
        var entries: [JSONValue] = []
        var added: [JSONValue] = []
        for (number, at) in changed.sorted(by: { $0.key < $1.key }) where at > since {
            let came = (born[number] ?? 0) > since
            if let part = now[number] {
                var line = Self.line(part, text: 80, away: !shown(part))
                line["kind"] = .string(came ? "+" : "~")
                if came { added.append(.object(line)) } else { entries.append(.object(line)) }
            } else if !came {
                entries.append(.object(["kind": .string("-"), "number": .number(Double(number))]))
            }
        }
        return .object([
            "key": .string(key),
            "from": .number(Double(since)),
            "count": .number(Double(count)),
            "entries": .array(entries + added)
        ])
    }
}
