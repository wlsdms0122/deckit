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
    // point it went to. A key, text or paste answers `{ to }`, the window it went to, or null where none. Refused
    // NOT_FOUND for a seat not at the desktop.
    public func entered(_ seat: String, _ event: [JSONName: JSONValue]) throws -> JSONValue {
        guard seat != Self.local, isSeated(seat) else {
            throw CallError("the seat is not at the desktop", kind: "NOT_FOUND", stage: "call")
        }
        if event["event"] == .string("pointer") { return try pointed(seat, event) }

        return try typed(seat, event)
    }

    // MARK: - Private
    // A press and a scroll go to the page laid at the point, front first, and a move with no button held too; a move
    // with a button held and the let go that ends it go to the page the press went down in, at the point of that page,
    // and reach nothing where no press is held. A press where no window lies reaches the desktop, and the seat's keys
    // go to its key window's content again; a press in a panel window leaves the seat's keys where they go.
    private func pointed(_ seat: String, _ event: [JSONName: JSONValue]) throws -> JSONValue {
        let given = JSONValue.object(event)
        guard Routes.placeOf(given) == .point, case let .number(x)? = event["x"], case let .number(y)? = event["y"]
        else { throw Self.refused("a pointer event is at a point, x and y, or at a ref") }
        guard Routes.noCount(given, ["button", "count"]) == nil else {
            throw Self.refused("a button and a count are integers of 0 or more")
        }
        guard let type = event["type"]?.string, ["move", "down", "up", "scroll"].contains(type) else {
            throw Self.refused("a pointer event is a move, down, up or scroll at a point")
        }
        let point = Point(x: x, y: y)
        let at = JSONValue.object(["x": .number(x), "y": .number(y)])
        var hand = hands[seat] ?? Hand()
        defer { hands[seat] = hand }
        let held = if case let .array(buttons)? = event["buttons"] { !buttons.isEmpty } else { hand.down != nil }
        if type == "up" || (type == "move" && held) {
            guard let down = hand.down else { return .object(["over": .null, "at": at]) }
            if type == "up" { hand.down = nil }
            try put(down.page, Self.event(event, at: Point(x: x - down.origin.x, y: y - down.origin.y)))
            return .object(["over": .number(Double(down.window)), "at": at])
        }
        let inside = point.x >= 0 && point.y >= 0 && point.x < stage.size.width && point.y < stage.size.height
        guard inside else { return .object(["over": .null, "at": at]) }
        guard let hit = stage.hit(layers(of: seat), at: point) else {
            if type == "down" {
                hand.keys = nil
                pressedDesktop(by: seat)
            }
            return .object(["over": .string("desktop"), "at": at])
        }
        let origin = Point(x: x - hit.at.x, y: y - hit.at.y)
        if let window = windowAt(hit.page) {
            try put(hit.page, Self.event(event, at: hit.at))
            guard type == "down" else { return .object(["over": .number(Double(window)), "at": at]) }
            hand.down = (window, hit.page, origin)
            hand.keys = (window, hit.page)
            pressed(by: seat, window)
            return .object(["over": .number(Double(window)), "key": .bool(true), "at": at])
        }
        guard type == "down", let panel = pressed(by: seat, panelOf: hit.page) else {
            try put(hit.page, Self.event(event, at: hit.at))
            return .object(["over": .null, "at": at])
        }
        try put(hit.page, Self.event(event, at: hit.at))
        hand.down = (panel, hit.page, origin)
        return .object(["over": .number(Double(panel)), "key": .bool(false), "at": at])
    }

    // A key, text or paste goes to the page the seat pressed last in its key window, while it is laid there; to the
    // key window's content where it pressed none.
    private func typed(_ seat: String, _ event: [JSONName: JSONValue]) throws -> JSONValue {
        guard let key = keyContent(seat) else { return .object(["to": .null]) }
        let keys = hands[seat]?.keys
        let page = keys.flatMap { keys in
            keys.window == key.window && windowAt(keys.page) == key.window ? keys.page : nil
        }
        try put(page ?? key.page, event)

        return .object(["to": .number(Double(key.window))])
    }

    private static func refused(_ message: String) -> CallError {
        CallError(message, kind: "INVALID_ARGUMENT", stage: "call")
    }

    // `event` at `point`, from the top left of the page it is put into.
    private static func event(_ event: [JSONName: JSONValue], at point: Point) -> [JSONName: JSONValue] {
        var event = event
        event["x"] = .number(point.x)
        event["y"] = .number(point.y)
        return event
    }
}
