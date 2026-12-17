//
//  ShellApps.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation
import Deck
import DeckitWire

// `shell.mods`, the shell's apps: `icon` open to every mod, each other member refused without deckit.mods as a page
// is.
@MainActor
public final class ShellApps {
    // MARK: - Property
    private unowned let handle: DeckitHandle
    private var listeners: [Int: () -> Void] = [:]
    private var next = 0
    private var isWatched = false

    // MARK: - Initializer
    init(_ handle: DeckitHandle) {
        self.handle = handle
    }

    // MARK: - Lifecycle
    // `apps-changed`: what `list` or `recent` answers changed, each listener told, answered with nothing.
    func asked(_ channel: String, _ body: JSONValue) -> JSONValue? {
        guard channel == Channels.ShellApps.changed.name else { return nil }
        for id in listeners.keys.sorted() { listeners[id]?() }
        return .null
    }

    // What it heard, let go as the lifecycle ends.
    func end() {
        listeners = [:]
    }

    // MARK: - Public
    // Every app mod, in the mods' order.
    public func list() async throws -> [ShellApp] {
        let answer = try await handle.ask(Channels.ShellApps.list, [:])
        guard case let .array(apps) = answer else {
            throw DeckitError.call("FAILED", "apps-list answered no apps")
        }
        return apps.compactMap(Self.app)
    }

    // The ids of the app mods open: the one in front first, each after in the order it was last in front.
    public func recent() async throws -> [String] {
        let answer = try await handle.ask(Channels.ShellApps.recent, [:])
        guard case let .array(ids) = answer else {
            throw DeckitError.call("FAILED", "apps-recent answered no ids")
        }
        return ids.compactMap { id in
            guard case let .string(text) = id else { return nil }
            return text
        }
    }

    // The app `id` as the person opens it: launched where it does not run, its windows in front where it does.
    public func open(_ id: String) async throws {
        _ = try await handle.ask(Channels.ShellApps.open, ["id": .string(id)])
    }

    // The end of the app `id`'s run asked.
    public func quit(_ id: String) async throws {
        _ = try await handle.ask(Channels.ShellApps.quit, ["id": .string(id)])
    }

    // The icon of the mod `id`, as `list` answers an app's: empty for one with none or an id that names no mod.
    public func icon(_ id: String) async throws -> String {
        let answer = try await handle.ask(Channels.ShellApps.icon, ["id": .string(id)])
        guard case let .string(icon) = answer else { return "" }
        return icon
    }

    // `listener` hears each change of what `list` or `recent` answers, with nothing said of it, until the off it
    // returns lets it go or the lifecycle ends.
    @discardableResult
    public func onChange(_ listener: @escaping () -> Void) async throws -> Off {
        if !isWatched {
            _ = try await handle.ask(Channels.ShellApps.watch, [:])
            isWatched = true
        }
        next += 1
        let id = next
        listeners[id] = listener
        return Off { [weak self] in self?.listeners[id] = nil }
    }

    // MARK: - Private
    private static func app(_ value: JSONValue) -> ShellApp? {
        guard case let .object(members) = value, case let .string(id)? = members["id"],
            case let .string(name)? = members["name"]
        else { return nil }
        var icon = ""
        if case let .string(text)? = members["icon"] { icon = text }
        var keywords: [String] = []
        if case let .array(words)? = members["keywords"] {
            keywords = words.compactMap { word in
                guard case let .string(text) = word else { return nil }
                return text
            }
        }
        return ShellApp(
            id: id,
            name: name,
            icon: icon,
            keywords: keywords,
            open: members["open"] == .bool(true),
            attention: members["attention"] == .bool(true)
        )
    }
}
