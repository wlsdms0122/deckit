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
    // `event`, `{ event, type, ..., source }`, entered for `seat` in its turn: a pointer event at a ref, and every
    // event of the seat that enters while one waits, waits for the seat's event before it. A pointer event answers
    // `{ over, key?, at }`: the window it reached or null, for a press whether the seat's keys go to that window after
    // it, and the desktop's point it went to. A key, text or paste answers `{ to }`, the window it went to, or null
    // where none. Refused NOT_FOUND for a seat not at the desktop.
    public func entered(_ seat: String, _ event: [JSONName: JSONValue]) async throws -> JSONValue {
        let ref = event["event"] == .string("pointer") ? event["ref"]?.string : nil
        let before = waits[seat]
        guard Routes.waits(ref: ref, carried: false, waiting: before != nil) else {
            return try turn(seat, event)
        }
        let answer = Task {
            _ = try? await before?.value
            return try await ref == nil ? turn(seat, event) : placed(seat, event)
        }
        waits[seat] = answer
        defer { if waits[seat] == answer { waits[seat] = nil } }
        return try await answer.value
    }

    // MARK: - Private
    private func turn(_ seat: String, _ event: [JSONName: JSONValue]) throws -> JSONValue {
        guard seat != Self.local, isSeated(seat) else { throw Self.notSeated }
        if event["event"] == .string("pointer") { return try pointed(seat, event) }

        return try typed(seat, event)
    }

    // A pointer event placed by `ref`, what a reading named: the pointer goes to the middle of what shows of it, and
    // the event enters there as one at that point does. Where another window covers that place in the seat's order,
    // the window the ref is of comes to the front of that order first, as the seat's press on it brings it, but for a
    // move with no button held, which presses nothing.
    private func placed(_ seat: String, _ event: [JSONName: JSONValue]) async throws -> JSONValue {
        guard seat != Self.local, isSeated(seat) else { throw Self.notSeated }
        guard Routes.placeOf(.object(event)) == .ref, let ref = event["ref"]?.string else {
            throw Self.refused("a pointer event is at a point, x and y, or at a ref")
        }
        let (at, window) = try await place(seat, ref)
        guard isSeated(seat) else { throw Self.notSeated }
        var event = event
        event["ref"] = nil
        event["x"] = .number(at.x)
        event["y"] = .number(at.y)
        let lone = Routes.hovers(type: event["type"]?.string ?? "", buttons: hands[seat]?.buttons ?? [])
        if !lone, let window, Routes.raises(window, reached: windowUnder(seat, at)) { press(window, by: seat) }

        return try pointed(seat, event)
    }

    // A press and a scroll go to the page laid at the point, front first, and a move with no button held too; a move
    // with a button held and the let go that ends it go to the page the press went down in, at the point of that page,
    // and reach nothing where no press is held; each window is where it rests (layers(of:)). A press on a part the
    // shell draws of a window is taken there (reach) and makes the window the seat's key window. A press where no
    // window lies reaches the desktop, and the seat's keys go to its key window's content again; a press in a panel
    // window leaves the seat's keys where they go.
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
        let button = if case let .number(button)? = event["button"] { Int(button) } else { 0 }
        hand.pointer = point
        if type == "down", !hand.buttons.contains(button) { hand.buttons.append(button) }
        if type == "up" { hand.buttons.removeAll { $0 == button } }
        hand.press = hand.buttons.isEmpty ? nil : hand.press ?? point
        defer {
            hands[seat] = hand
            acted(seat)
        }
        let held = if case let .array(buttons)? = event["buttons"] { !buttons.isEmpty } else { hand.down != nil }
        if type == "up" || (type == "move" && held) {
            guard let down = hand.down else { return .object(["over": .null, "at": at]) }
            if type == "up" { hand.down = nil }
            try reach(down.page, event, at: Point(x: x - down.origin.x, y: y - down.origin.y), by: seat)
            return .object(["over": .number(Double(down.window)), "at": at])
        }
        let inside = point.x >= 0 && point.y >= 0 && point.x < stage.size.width && point.y < stage.size.height
        guard inside else { return .object(["over": .null, "at": at]) }
        guard let hit = stage.hit(layers(of: seat), at: point) else {
            if type == "down" {
                hand.keys = nil
                pressedDesktop(by: seat, at: point)
            }
            return .object(["over": .string("desktop"), "at": at])
        }
        let origin = Point(x: x - hit.at.x, y: y - hit.at.y)
        if let window = windowAt(hit.page) {
            try put(hit.page, Self.event(event, at: hit.at))
            guard type == "down" else { return .object(["over": .number(Double(window)), "at": at]) }
            hand.down = (window, hit.page, origin)
            hand.keys = (window, hit.page)
            pressed(by: seat, window, at: point)
            return .object(["over": .number(Double(window)), "key": .bool(true), "at": at])
        }
        if let window = windowOverlaid(hit.page) {
            try put(hit.page, Self.event(event, at: hit.at))
            if type == "down" { hand.down = (window, hit.page, origin) }
            return .object(["over": .number(Double(window)), "at": at])
        }
        if let window = windowDrawing(hit.page) {
            if type == "down" { hand.down = (window, hit.page, origin) }
            try reach(hit.page, event, at: hit.at, by: seat)
            guard type == "down" else { return .object(["over": .number(Double(window)), "at": at]) }
            if hit.page is WindowDialog {
                hand.keys = (window, hit.page)
                pressed(by: seat, window, at: point)
            }
            return .object(["over": .number(Double(window)), "key": .bool(true), "at": at])
        }
        guard type == "down", let panel = pressed(by: seat, panelOf: hit.page, at: point, inside: hit.at) else {
            if type == "down", let overlay = floatingAt(hit.page) { hand.down = (overlay, hit.page, origin) }
            try put(hit.page, Self.event(event, at: hit.at))
            return .object(["over": .null, "at": at])
        }
        try put(hit.page, Self.event(event, at: hit.at))
        hand.down = (panel, hit.page, origin)
        return .object(["over": .number(Double(panel)), "key": .bool(keyContent(seat)?.window == panel), "at": at])
    }

    // A key, text or paste goes to the page the seat pressed last in its key window, while it is laid there, or to
    // the window's dialogs it pressed last while one stands, as the machine's keys do (typed(_:into:)); to the key
    // window's content where it pressed none.
    private func typed(_ seat: String, _ event: [JSONName: JSONValue]) throws -> JSONValue {
        guard let key = keyContent(seat) else { return .object(["to": .null]) }
        let last = hands[seat]?.keys.flatMap { keys in keys.window == key.window ? keys.page : nil }
        if let dialog = last as? WindowDialog, windowDrawing(dialog) == key.window,
            !dialogs.inWindow(key.window).isEmpty {
            Self.typed(event, into: dialog)
        } else {
            try put(last.flatMap { windowAt($0) == key.window ? $0 : nil } ?? key.page, event)
        }

        return .object(["to": .number(Double(key.window))])
    }

    // A key put taken by `dialog` as the machine's key is: Return, Escape and Backspace by name, a key typing one
    // character with no command or control held as that text; and text inserted as its text.
    private static func typed(_ event: [JSONName: JSONValue], into dialog: WindowDialog) {
        let held = event["modifiers"]?.array?.compactMap(\.string) ?? []
        switch (event["event"]?.string, event["type"]?.string) {
        case ("key", "down"):
            let key = event["key"]?.string ?? ""
            if ["Enter", "Escape", "Backspace"].contains(key) { return dialog.keyed(key, nil) }
            guard key.count == 1, !held.contains("meta"), !held.contains("control") else { return }
            dialog.typed(key)

        case ("text", "insert"):
            dialog.typed(event["text"]?.string ?? "")

        default:
            break
        }
    }

    // `event` at `point` of `page` put into it, or, on a part the shell draws of a window, taken there as the
    // machine's pointer is: a press and let go of the main button on its frame or its buttons, a press of it on its
    // dialogs, and a press of another button as a press in the window.
    // The normal window or panel window whose content `page` is the overlay of, or nil: a press there holds that
    // window, so what follows it, to the let go, reaches the overlay too.
    private func windowOverlaid(_ page: any StagePage) -> Int? {
        let owner = overlay.ownerOf(page)
        guard owner !== page else { return nil }
        if let window = windows.values.first(where: { $0.content === owner }) { return window.id }
        return panelsStanding().first { $0.panel.content === owner }?.panel.id
    }

    private func reach(_ page: any StagePage, _ event: [JSONName: JSONValue], at point: Point, by seat: String) throws {
        guard let id = windowDrawing(page) else { return try put(page, Self.event(event, at: point)) }
        let type = event["type"]?.string ?? ""
        guard [nil, .number(0)].contains(event["button"]) else {
            if type == "down" { press(id, by: seat) }
            return
        }
        switch page {
        case let frame as WindowFrame:
            let count = if case let .number(count)? = event["count"] { Int(count) } else { 1 }
            let rest = seat == Self.local ? nil : manager.frameOf(id)
            frame.pointed(type, at: point, count: count, by: seat, frame: rest)
        case let buttons as WindowButtons:
            buttons.pointed(type, at: point, by: seat)
        default:
            (page as? WindowDialog)?.pointed(type, at: point, by: seat)
        }
    }

    // The window a press at `point` reaches in what is laid for `seat`, its content or a part the shell draws of it;
    // or nil where it reaches the desktop, a panel window or nothing.
    private func windowUnder(_ seat: String, _ point: Point) -> Int? {
        guard let hit = stage.hit(layers(of: seat), at: point) else { return nil }
        return windowAt(hit.page) ?? windowDrawing(hit.page)
    }

    private static var notSeated: CallError {
        CallError("the seat is not at the desktop", kind: "NOT_FOUND", stage: "call")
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
