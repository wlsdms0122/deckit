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

// The windows the mod opens on the app's desktop, each closed at the lifecycle's end. A surface the app names is a
// window's content, by the window's id, or its overlay, by the surface the app answered for it (`overlays`). A state
// the app tells of a window before its open answers is heard just after, once the mod has its handle.
@MainActor
public final class ShellWindows {
    // MARK: - Property
    private unowned let handle: DeckitHandle
    private let carrier: (any SurfaceCarrier)?
    private let theme: ShellTheme
    private var open: [Int: WindowHandle] = [:]
    private var overlays: [Int: WindowHandle] = [:]
    private var early: [Int: [JSONName: JSONValue]] = [:] // the last state told of a window before its open answered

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
            early[Int(number)] = nil
            guard let window = open.removeValue(forKey: Int(number)) else { return }
            overlays = overlays.filter { $0.value !== window }
            window.closed()

        case Channels.ShellWindow.state.name:
            guard let window = open[Int(number)] else { return early[Int(number)] = members }
            early[Int(number)] = nil
            window.told(members)

        case Channels.ShellSurface.size.name:
            guard case let .number(width)? = members["width"], case let .number(height)? = members["height"],
                case let .number(scale)? = members["scale"]
            else { return }
            do {
                try window(of: Int(number))?.sized(Int(number), width: width, height: height, scale: scale)
            } catch {
                log("surface \(Int(number)) not sized: \(error)")
            }

        case Channels.ShellOverlay.frame.name:
            open[Int(number)]?.framed(members)

        default:
            break
        }
    }

    // `surface-input`: the event put into the window's content, answered with whether a key down was taken and
    // whether it is a press on a drag region of the content, which drags the window.
    // `surface-read`: what the reader of the window's content answers a call, null where nothing reads it.
    func asked(_ channel: String, _ body: JSONValue) -> JSONValue? {
        switch channel {
        case Channels.ShellSurface.input.name:
            guard case let .object(members) = body, case let .number(number)? = members["id"],
                case let .object(event)? = members["event"]
            else { return .object(["taken": .bool(false)]) }
            let window = window(of: Int(number))
            let drags = window?.drags(Int(number), event) ?? false
            let taken = window?.input(Int(number), event) ?? false
            return .object(["taken": .bool(taken), "drags": .bool(drags)])

        case Channels.ShellSurface.read.name:
            guard case let .object(members) = body, case let .number(number)? = members["id"],
                case let .string(call)? = members["call"]
            else { return .null }
            return window(of: Int(number))?.read(Int(number), call) ?? .null

        default:
            return nil
        }
    }

    // Each window open closed, as the lifecycle ends.
    func closeAll() {
        for window in open.values { try? window.close() }
        for window in open.values { window.closed() }
        open = [:]
        overlays = [:]
        early = [:]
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
        let overlay = PresentationOverlay()
        let window = WindowHandle(
            id: id,
            title: options.title ?? "",
            content: themed(options.content),
            overlay: overlay,
            overlayContent: themed(.view(AnyView(OverlayContent(overlay: overlay)))),
            handle: handle,
            carrier: carrier
        )
        window.onOverlay = { [weak self, weak window] surface in self?.overlays[surface] = window }
        open[id] = window
        Task { @MainActor [weak self] in
            guard let self, let state = early.removeValue(forKey: id) else { return }
            open[id]?.told(state)
        }

        return window
    }

    // A page laid in the window `id` was pressed: what its content presents is put away.
    func pagePressed(_ id: Int) {
        open[id]?.pagePressed()
    }

    // MARK: - Private
    // The window whose content or overlay is surface `surface`.
    private func window(of surface: Int) -> WindowHandle? {
        open[surface] ?? overlays[surface]
    }

    // A SwiftUI content in the theme's current look.
    private func themed(_ content: WindowContent) -> WindowContent {
        guard case let .view(root) = content else { return content }
        return .view(AnyView(root.modifier(ThemeEnvironment(theme: theme))))
    }
}
