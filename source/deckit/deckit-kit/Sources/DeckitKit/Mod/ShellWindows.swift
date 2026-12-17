//
//  ShellWindows.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import Deck
import DeckitWire
import SwiftUI

// The windows the mod opens on the app's desktop, each closed at the lifecycle's end.
@MainActor
public final class ShellWindows {
    // MARK: - Property
    private unowned let handle: DeckitHandle
    private let carrier: (any SurfaceCarrier)?
    private let theme: ShellTheme
    private var open: [Int: WindowHandle] = [:]

    // MARK: - Initializer
    init(_ handle: DeckitHandle, carrier: (any SurfaceCarrier)?, theme: ShellTheme) {
        self.handle = handle
        self.carrier = carrier
        self.theme = theme
    }

    // MARK: - Lifecycle
    func heard(_ channel: String, _ body: JSONValue) {
        guard case let .object(members) = body, case let .number(number)? = members["id"] else { return }
        switch channel {
        case Channels.ShellWindow.closed.name:
            open.removeValue(forKey: Int(number))?.closed()

        case Channels.ShellWindow.state.name:
            open[Int(number)]?.told(members)

        case Channels.ShellSurface.size.name:
            guard case let .number(width)? = members["width"], case let .number(height)? = members["height"],
                case let .number(scale)? = members["scale"]
            else { return }
            do {
                try open[Int(number)]?.sized(width: width, height: height, scale: scale)
            } catch {
                log("surface \(Int(number)) not sized: \(error)")
            }

        default:
            break
        }
    }

    // `surface-input`: the event put into the window's content, answered with whether a key down was taken.
    // `surface-read`: what the reader of the window's content answers a call, null where nothing reads it.
    func asked(_ channel: String, _ body: JSONValue) -> JSONValue? {
        switch channel {
        case Channels.ShellSurface.input.name:
            guard case let .object(members) = body, case let .number(number)? = members["id"],
                case let .object(event)? = members["event"]
            else { return .object(["taken": .bool(false)]) }
            return .object(["taken": .bool(open[Int(number)]?.input(event) ?? false)])

        case Channels.ShellSurface.read.name:
            guard case let .object(members) = body, case let .number(number)? = members["id"],
                case let .string(call)? = members["call"]
            else { return .null }
            return open[Int(number)]?.read(call) ?? .null

        default:
            return nil
        }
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
        if let anchor = options.anchor {
            body["anchor"] = .object(["mod": .string(anchor.mod), "id": .string(anchor.id)])
        }
        if let place = options.place { body["place"] = .string(place) }
        body["activates"] = .bool(options.activates)
        if let titleBar = options.titleBar { body["titleBar"] = .string(titleBar) }
        let answer = try await handle.ask(Channels.ShellWindow.open, body)
        guard case let .object(members) = answer, case let .number(number)? = members["id"] else {
            throw DeckitError.call("FAILED", "window-open answered no id")
        }
        let id = Int(number)
        if let window = open[id] { return window }
        let window = WindowHandle(
            id: id,
            title: options.title ?? "",
            content: themed(options.content),
            handle: handle,
            carrier: carrier
        )
        open[id] = window

        return window
    }

    // MARK: - Private
    // A SwiftUI content in the theme's current look.
    private func themed(_ content: WindowContent) -> WindowContent {
        guard case let .view(root) = content else { return content }
        return .view(AnyView(root.modifier(ThemeEnvironment(theme: theme))))
    }
}
