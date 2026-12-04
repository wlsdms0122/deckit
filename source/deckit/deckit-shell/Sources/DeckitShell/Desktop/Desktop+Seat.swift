//
//  Desktop+Seat.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitSystem

// What a seat's devices do, entering the desktop: put into a page (`put`), never given the window's keyboard, so the
// order of the windows and the key window of the host app's window stay.
extension Desktop {
    // MARK: - Public
    // `event`, `{ event, type, ..., source }`, entered for `seat`. A pointer event answers `{ over, key?, at }`: the
    // window it reached or null, for a press whether the seat's keys go to that window after it, and the desktop's
    // point it went to. A key, text or paste answers `{ to }`, the window it went to, or null where none.
    public func entered(_ seat: String, _ event: [JSONName: JSONValue]) throws -> JSONValue {
        if event["event"] == .string("pointer") { return try pointed(seat, event) }

        return try typed(seat, event)
    }

    // MARK: - Private
    // A press and a scroll go to the page laid at the point, front first, and a move with no button held too; a move
    // with a button held and the let go that ends it go to the page the press went down in, at the point of that page.
    private func pointed(_ seat: String, _ event: [JSONName: JSONValue]) throws -> JSONValue {
        guard case let .number(x)? = event["x"], case let .number(y)? = event["y"] else {
            throw CallError("a pointer event is at a point, x and y", kind: "INVALID_ARGUMENT", stage: "call")
        }
        let point = Point(x: x, y: y)
        let at = JSONValue.object(["x": .number(x), "y": .number(y)])
        let type = event["type"]
        var hand = hands[seat] ?? Hand()
        defer { hands[seat] = hand }
        let held = if case let .array(buttons)? = event["buttons"] { !buttons.isEmpty } else { hand.down != nil }
        if let down = hand.down, type == .string("up") || (type == .string("move") && held) {
            if type == .string("up") { hand.down = nil }
            try put(down.page, Self.event(event, at: Point(x: x - down.origin.x, y: y - down.origin.y)))
            return .object(["over": .number(Double(down.window)), "at": at])
        }
        guard let hit = stage.hit(laidLayers, at: point), let window = windowAt(hit.page) else {
            return .object(["over": .null, "at": at])
        }
        try put(hit.page, Self.event(event, at: hit.at))
        guard type == .string("down") else { return .object(["over": .number(Double(window)), "at": at]) }
        hand.down = (window, hit.page, Point(x: x - hit.at.x, y: y - hit.at.y))
        hand.keys = (window, hit.page)
        pressed(by: seat, window)

        return .object(["over": .number(Double(window)), "key": .bool(true), "at": at])
    }

    // A key, text or paste goes to the page the seat pressed last, while it is laid in the window it was.
    private func typed(_ seat: String, _ event: [JSONName: JSONValue]) throws -> JSONValue {
        guard let keys = hands[seat]?.keys, windowAt(keys.page) == keys.window else { return .object(["to": .null]) }
        try put(keys.page, event)

        return .object(["to": .number(Double(keys.window))])
    }

    // `event` at `point`, from the top left of the page it is put into.
    private static func event(_ event: [JSONName: JSONValue], at point: Point) -> [JSONName: JSONValue] {
        var event = event
        event["x"] = .number(point.x)
        event["y"] = .number(point.y)
        return event
    }
}
