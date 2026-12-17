//
//  ShellSpaces.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation
import Deck
import DeckitWire

// `shell.spaces`, the shell's spaces, each member refused without deckit.spaces as a page is. Each call but `size`
// answers the spaces in their order once what it does is done.
@MainActor
public final class ShellSpaces {
    // MARK: - Property
    private unowned let handle: DeckitHandle
    private var listeners: [() -> Void] = []
    private var isWatched = false

    // MARK: - Initializer
    init(_ handle: DeckitHandle) {
        self.handle = handle
    }

    // MARK: - Lifecycle
    // `spaces-changed`: the spaces or the size of the desktop changed, each listener told, answered with nothing.
    func asked(_ channel: String, _ body: JSONValue) -> JSONValue? {
        guard channel == Channels.ShellSpaces.changed.name else { return nil }
        for listener in listeners { listener() }
        return .null
    }

    // What it heard, let go as the lifecycle ends.
    func end() {
        listeners = []
    }

    // MARK: - Public
    // The spaces, in their order.
    public func list() async throws -> [ShellSpace] {
        try Self.spaces(try await handle.ask(Channels.ShellSpaces.read, [:]))
    }

    // The size of the desktop each space is.
    public func size() async throws -> CGSize {
        let answer = try await handle.ask(Channels.ShellSpaces.read, [:])
        guard case let .object(members) = answer, case let .object(size)? = members["size"],
            case let .number(width)? = size["width"], case let .number(height)? = size["height"]
        else {
            throw DeckitError.call("FAILED", "spaces-read answered no size")
        }
        return CGSize(width: width, height: height)
    }

    // A space named `name` added after the others.
    @discardableResult
    public func add(_ name: String) async throws -> [ShellSpace] {
        try Self.spaces(try await handle.ask(Channels.ShellSpaces.add, ["name": .string(name)]))
    }

    // The space `space` removed, its windows and seats moved to another.
    @discardableResult
    public func remove(_ space: String) async throws -> [ShellSpace] {
        try Self.spaces(try await handle.ask(Channels.ShellSpaces.remove, ["space": .string(space)]))
    }

    // The space `space` named `name`.
    @discardableResult
    public func rename(_ space: String, _ name: String) async throws -> [ShellSpace] {
        let answer = try await handle.ask(
            Channels.ShellSpaces.rename,
            ["space": .string(space), "name": .string(name)]
        )
        return try Self.spaces(answer)
    }

    // The space `space` drawn on `background`, or on none with nil.
    @discardableResult
    public func setBackground(_ space: String, _ background: String?) async throws -> [ShellSpace] {
        let answer = try await handle.ask(
            Channels.ShellSpaces.setBackground,
            ["space": .string(space), "background": background.map(JSONValue.string) ?? .null]
        )
        return try Self.spaces(answer)
    }

    // The spaces put in the order of their ids `spaces`.
    @discardableResult
    public func reorder(_ spaces: [String]) async throws -> [ShellSpace] {
        let answer = try await handle.ask(
            Channels.ShellSpaces.reorder,
            ["spaces": .array(spaces.map(JSONValue.string))]
        )
        return try Self.spaces(answer)
    }

    // The seat the mod acts for taken to the space `space`.
    @discardableResult
    public func go(_ space: String) async throws -> [ShellSpace] {
        try Self.spaces(try await handle.ask(Channels.ShellSpaces.go, ["space": .string(space)]))
    }

    // The window `window` moved to the space `space`.
    @discardableResult
    public func moveWindow(_ window: Int, _ space: String) async throws -> [ShellSpace] {
        let answer = try await handle.ask(
            Channels.ShellSpaces.moveWindow,
            ["window": .number(Double(window)), "space": .string(space)]
        )
        return try Self.spaces(answer)
    }

    // `listener` hears each change of the spaces and of the size of the desktop, with nothing said of it, until the
    // lifecycle ends.
    public func onChange(_ listener: @escaping () -> Void) async throws {
        if !isWatched {
            _ = try await handle.ask(Channels.ShellSpaces.watch, [:])
            isWatched = true
        }
        listeners.append(listener)
    }

    // MARK: - Private
    private static func spaces(_ answer: JSONValue) throws -> [ShellSpace] {
        guard case let .object(members) = answer, case let .array(spaces)? = members["spaces"] else {
            throw DeckitError.call("FAILED", "the shell answered no spaces")
        }
        return spaces.compactMap(Self.space)
    }

    private static func space(_ value: JSONValue) -> ShellSpace? {
        guard case let .object(members) = value, case let .string(id)? = members["id"],
            case let .string(name)? = members["name"]
        else { return nil }
        var background: String?
        if case let .string(text)? = members["background"] { background = text }
        var seats: [String] = []
        if case let .array(ids)? = members["seats"] {
            seats = ids.compactMap { seat in
                guard case let .string(text) = seat else { return nil }
                return text
            }
        }
        var windows: [ShellSpaceWindow] = []
        if case let .array(given)? = members["windows"] { windows = given.compactMap(Self.window) }
        return ShellSpace(id: id, name: name, background: background, seats: seats, windows: windows)
    }

    private static func window(_ value: JSONValue) -> ShellSpaceWindow? {
        guard case let .object(members) = value, case let .number(id)? = members["id"],
            case let .string(mod)? = members["mod"]
        else { return nil }
        var frame = CGRect.zero
        if case let .object(edges)? = members["frame"] {
            frame = CGRect(
                x: Self.number(edges["x"]),
                y: Self.number(edges["y"]),
                width: Self.number(edges["width"]),
                height: Self.number(edges["height"])
            )
        }
        return ShellSpaceWindow(id: Int(id), mod: mod, frame: frame)
    }

    private static func number(_ value: JSONValue?) -> Double {
        guard case let .number(number)? = value else { return 0 }
        return number
    }
}
