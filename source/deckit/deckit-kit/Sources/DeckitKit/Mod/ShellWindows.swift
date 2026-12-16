//
//  ShellWindows.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import Deck
import DeckitWire

// The windows the mod opens on the app's desktop, each closed at the lifecycle's end.
@MainActor
public final class ShellWindows {
    // MARK: - Property
    private unowned let handle: DeckitHandle
    private var open: [Int: WindowHandle] = [:]

    // MARK: - Initializer
    init(_ handle: DeckitHandle) {
        self.handle = handle
    }

    // MARK: - Lifecycle
    func heard(_ channel: String, _ body: JSONValue) {
        guard channel == Channels.ShellWindow.closed.name, case let .object(members) = body,
            case let .number(number)? = members["id"]
        else { return }
        open.removeValue(forKey: Int(number))?.closed()
    }

    // Each window open closed, as the lifecycle ends.
    func closeAll() {
        for window in open.values { try? window.close() }
        for window in open.values { window.closed() }
        open = [:]
    }

    // MARK: - Public
    // The window `options` name, opened or ordered front; refused as the app refuses `window-open`.
    public func open(_ options: WindowOptions) async throws -> WindowHandle {
        var body: [JSONName: JSONValue] = ["name": .string(options.name), "level": .string(options.level)]
        if let width = options.width { body["width"] = .number(width) }
        if let height = options.height { body["height"] = .number(height) }
        if let title = options.title { body["title"] = .string(title) }
        let answer = try await handle.ask(Channels.ShellWindow.open, body)
        guard case let .object(members) = answer, case let .number(number)? = members["id"] else {
            throw DeckitError.call("FAILED", "window-open answered no id")
        }
        let id = Int(number)
        if let window = open[id] { return window }
        let window = WindowHandle(id: id, content: options.content, handle: handle)
        open[id] = window

        return window
    }
}
