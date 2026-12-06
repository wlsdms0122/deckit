//
//  Driver.swift
//  DeckitApp
//
//  Created by JSilver on 12/6/26.
//

import AppKit
import WebKit
import Deck
import DeckitShell
import DeckitWeb

// Answers a driver on the loopback port `port`, a call `{ id, kind, ... }` a line, with `{ id, value }` or
// `{ id, error }`:
// - `pages`: `[{ id, url }]`, every page open, a mod's page by its mod's id and a web page by its number;
// - `evaluate { page, expression, world }`: the expression's value as JSON, in the page's world or, for `deckit`,
//   in deckit's;
// - `key { page, key, code, modifiers }`: the key pressed and let go in the page, the page given the keyboard first;
// - `mouse { page, type, x, y, button, clicks }`: `down`, `up`, `dragged` or `moved` at the point from the page's
//   top left, a press giving the page the keyboard first;
// - `kill { page }`: the page's web process ended.
// Input goes to the page's view alone, in the window it is in.
@MainActor
final class Driver {
    private struct Failure: Error, CustomStringConvertible {
        let description: String

        init(_ description: String) {
            self.description = description
        }
    }

    // MARK: - Property
    private static let deckitWorld = WKContentWorld.world(name: "deckit")
    private static let modifiers: [String: NSEvent.ModifierFlags] = [
        "alt": .option, "control": .control, "meta": .command, "shift": .shift
    ]
    // What a key the web names types, where its name is not the text.
    private static let characters = ["Enter": "\r", "Tab": "\t", "Backspace": "\u{7F}", "Escape": "\u{1B}"]

    var web: WebPages?
    private let modPages: @MainActor () -> [ModPage]
    private var socket: DriverSocket?

    // MARK: - Initializer
    init(port: UInt16, modPages: @escaping @MainActor () -> [ModPage]) {
        self.modPages = modPages
        socket = DriverSocket(port: port, heard: { [weak self] message in self?.answer(message) }, closed: {})
    }

    // MARK: - Public
    func start() {
        socket?.start()
    }

    // MARK: - Private
    private func answer(_ message: JSONValue) {
        guard case let .object(call) = message, let id = call["id"] else { return }
        Task {
            do {
                let value = try await run(call)
                socket?.say(.object(["id": id, "value": value]))
            } catch {
                socket?.say(.object(["id": id, "error": .string("\(error)")]))
            }
        }
    }

    private func run(_ call: [JSONName: JSONValue]) async throws -> JSONValue {
        switch Self.text(call["kind"]) {
        case "pages":
            return .array(pages().map { page in
                .object(["id": page.id, "url": .string(page.view.url?.absoluteString ?? "")])
            })

        case "evaluate":
            let world = Self.text(call["world"]) == "deckit" ? Self.deckitWorld : .page
            return try await evaluate(Self.text(call["expression"]) ?? "", in: view(of: call["page"]), world: world)

        case "key":
            try key(call, into: view(of: call["page"]))
            return .null

        case "mouse":
            try mouse(call, into: view(of: call["page"]))
            return .null

        case "kill":
            try end(view(of: call["page"]))
            return .null

        default:
            throw Failure("no call \(call["kind"] ?? .null)")
        }
    }

    private func pages() -> [(id: JSONValue, view: WKWebView)] {
        let mods = modPages().compactMap { page in
            (page.view as? WKWebView).map { view in (JSONValue.string(page.mod), view) }
        }
        let webs = (web?.ids ?? []).compactMap { id in
            web?.view(of: id).map { view in (JSONValue.number(Double(id)), view) }
        }

        return mods + webs
    }

    private func view(of page: JSONValue?) throws -> WKWebView {
        guard let found = pages().first(where: { open in open.id == page }) else {
            throw Failure("no page \(page ?? .null)")
        }

        return found.view
    }

    private func evaluate(_ expression: String, in view: WKWebView, world: WKContentWorld) async throws -> JSONValue {
        let text: String = try await withCheckedThrowingContinuation { continuation in
            view.callAsyncJavaScript(
                "return JSON.stringify(await (\n\(expression)\n)) ?? 'null'",
                arguments: [:],
                in: nil,
                in: world
            ) { result in
                continuation.resume(with: result.map { value in (value as? String) ?? "null" })
            }
        }

        return try JSONDecoder().decode(JSONValue.self, from: Data(text.utf8))
    }

    private func key(_ call: [JSONName: JSONValue], into view: WKWebView) throws {
        let window = try Self.window(of: view)
        guard let code = KeyCode(name: Self.text(call["code"]) ?? "") else {
            throw Failure("no key code \(call["code"] ?? .null)")
        }
        let key = Self.text(call["key"]) ?? ""
        let characters = Self.characters[key] ?? key
        window.makeFirstResponder(view)
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            guard let event = NSEvent.keyEvent(
                with: type,
                location: .zero,
                modifierFlags: Self.flags(call["modifiers"]),
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                characters: characters,
                charactersIgnoringModifiers: characters,
                isARepeat: false,
                keyCode: code.value
            ) else {
                throw Failure("no key event \(key)")
            }
            if type == .keyDown { view.keyDown(with: event) } else { view.keyUp(with: event) }
        }
    }

    private func mouse(_ call: [JSONName: JSONValue], into view: WKWebView) throws {
        let window = try Self.window(of: view)
        let x = Self.number(call["x"]) ?? 0
        let y = Self.number(call["y"]) ?? 0
        let point = CGPoint(x: x, y: view.isFlipped ? y : view.bounds.height - y)
        let button = Int(Self.number(call["button"]) ?? 0)
        let types: [String: [NSEvent.EventType]] = [
            "down": [.leftMouseDown, .otherMouseDown, .rightMouseDown],
            "up": [.leftMouseUp, .otherMouseUp, .rightMouseUp],
            "dragged": [.leftMouseDragged, .otherMouseDragged, .rightMouseDragged],
            "moved": [.mouseMoved, .mouseMoved, .mouseMoved]
        ]
        guard let type = types[Self.text(call["type"]) ?? ""]?[min(max(button, 0), 2)],
              let event = NSEvent.mouseEvent(
                with: type,
                location: view.convert(point, to: nil),
                modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: Int(Self.number(call["clicks"]) ?? 1),
                pressure: [.leftMouseUp, .otherMouseUp, .rightMouseUp, .mouseMoved].contains(type) ? 0 : 1
              ) else {
            throw Failure("no mouse event \(call["type"] ?? .null)")
        }
        switch type {
        case .leftMouseDown:
            window.makeFirstResponder(view)
            view.mouseDown(with: event)

        case .rightMouseDown:
            window.makeFirstResponder(view)
            view.rightMouseDown(with: event)

        case .otherMouseDown:
            window.makeFirstResponder(view)
            view.otherMouseDown(with: event)

        case .leftMouseUp:
            view.mouseUp(with: event)

        case .rightMouseUp:
            view.rightMouseUp(with: event)

        case .otherMouseUp:
            view.otherMouseUp(with: event)

        case .leftMouseDragged:
            view.mouseDragged(with: event)

        case .rightMouseDragged:
            view.rightMouseDragged(with: event)

        case .otherMouseDragged:
            view.otherMouseDragged(with: event)

        default:
            view.mouseMoved(with: event)
        }
    }

    private func end(_ view: WKWebView) throws {
        let name = "_webProcessIdentifier"
        guard view.responds(to: NSSelectorFromString(name)), let process = view.value(forKey: name) as? Int32,
              process > 0 else {
            throw Failure("no web process")
        }

        kill(process, SIGKILL)
    }

    private static func window(of view: WKWebView) throws -> NSWindow {
        guard let window = view.window else { throw Failure("the page is in no window") }
        return window
    }

    private static func flags(_ value: JSONValue?) -> NSEvent.ModifierFlags {
        guard case let .array(names) = value else { return [] }
        return names.reduce(into: []) { flags, name in flags.formUnion(modifiers[text(name) ?? ""] ?? []) }
    }

    private static func text(_ value: JSONValue?) -> String? {
        guard case let .string(text) = value else { return nil }
        return text
    }

    private static func number(_ value: JSONValue?) -> Double? {
        guard case let .number(number) = value else { return nil }
        return number
    }
}
