//
//  Put+JSONValue.swift
//  DeckitWeb
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Deck

extension Put {
    // MARK: - Initializer
    // An event as it is written, `{ event, type, ... }`: a pointer `{ x, y, button?, buttons?, count?, dx?, dy? }`,
    // a key `{ code, key?, repeat? }`, a text `{ text? }` or a clipboard paste `{ text? }`, each with `modifiers?`.
    public init(_ event: [JSONName: JSONValue]) throws {
        let text = { (name: String) throws -> String? in
            try Self.member(event, name) { if case let .string(text) = $0 { text } else { nil } }
        }
        let number = { (name: String) throws -> Double? in
            try Self.member(event, name) { if case let .number(number) = $0 { number } else { nil } }
        }
        let list = { (name: String) throws -> [JSONValue]? in
            try Self.member(event, name) { if case let .array(list) = $0 { list } else { nil } }
        }
        var modifiers: NSEvent.ModifierFlags = []
        for name in try list("modifiers") ?? [] {
            guard case let .string(name) = name, let flag = Self.modifiers.first(where: { $0.name == name })?.flag
            else {
                throw PutError("no modifier \(name)")
            }
            modifiers.insert(flag)
        }
        switch (try text("event"), try text("type")) {
        case let ("pointer", type?):
            guard let kind = Pointer.Kind(rawValue: type), let x = try number("x"), let y = try number("y") else {
                throw PutError("a pointer event is { type, x, y }, its type move, down, up or scroll")
            }
            self = .pointer(Pointer(
                kind: kind,
                point: CGPoint(x: x, y: y),
                button: Int(try number("button") ?? 0),
                buttons: try list("buttons").map { buttons in
                    try buttons.map { button in
                        guard case let .number(button) = button else { throw PutError("a button is a number") }
                        return Int(button)
                    }
                },
                modifiers: modifiers,
                count: Int(try number("count") ?? 1),
                delta: CGVector(dx: try number("dx") ?? 0, dy: try number("dy") ?? 0)
            ))

        case let ("key", type?) where type == "down" || type == "up":
            guard let code = try text("code").flatMap(KeyCode.init(name:)) else {
                throw PutError("a key is named by its code")
            }
            self = .key(Key(
                isDown: type == "down",
                code: code,
                key: try text("key") ?? "",
                modifiers: modifiers,
                isRepeat: try Self.member(event, "repeat") { if case let .bool(flag) = $0 { flag } else { nil } }
                    ?? false
            ))

        case ("text", "insert"):
            self = .text(.insert(try text("text") ?? ""))

        case ("text", "compose"):
            self = .text(.compose(try text("text") ?? ""))

        case ("text", "commit"):
            self = .text(.commit)

        case ("text", "cancel"):
            self = .text(.cancel)

        case ("clipboard", "paste"):
            self = .paste(try text("text") ?? "")

        default:
            throw PutError("an event put is a pointer, a key, a text or a paste, of a type it has")
        }
    }

    // MARK: - Public
    // MARK: - Private
    // The member `name` of `event` as `read` reads it, nil where it is not there or null.
    private static func member<Value>(
        _ event: [JSONName: JSONValue],
        _ name: String,
        _ read: (JSONValue) -> Value?
    ) throws -> Value? {
        guard let value = event[JSONName(name)], value != .null else { return nil }
        guard let read = read(value) else { throw PutError("the member \(name) of an event is not its kind") }

        return read
    }
}
