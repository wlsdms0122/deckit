//
//  Mods.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire

// `mods`, what deckit.mods lets a mod do to every mod: each a request answering what the app answers, refused as the
// app refuses it. `onChange` is no request: it throws NOT_PERMITTED for a mod not granted deckit.mods.
@MainActor
public final class Mods {
    // MARK: - Property
    private unowned let handle: DeckitHandle
    private var listeners: [Int: @MainActor () -> Void] = [:]
    private var next = 0
    private var isWatched = false
    private var isTelling = false

    // MARK: - Initializer
    init(_ handle: DeckitHandle) {
        self.handle = handle
    }

    // MARK: - Public
    public func list() async throws -> Value {
        try await ask(Channels.DeckitMods.list)
    }

    public func runs() async throws -> Value {
        try await ask(Channels.DeckitMods.runs)
    }

    public func interfaces() async throws -> Value {
        try await ask(Channels.DeckitMods.interfaces)
    }

    public func install(_ folder: String, dryRun: Bool = false) async throws -> Value {
        try await ask(Channels.DeckitMods.install, ["folder": .string(folder), "dryRun": .bool(dryRun)])
    }

    public func remove(_ id: String, erase: Bool) async throws -> Value {
        try await ask(Channels.DeckitMods.remove, ["id": .string(id), "erase": .bool(erase)])
    }

    public func launch(_ id: String) async throws -> Value {
        try await ask(Channels.DeckitMods.launch, ["id": .string(id)])
    }

    public func quit(_ id: String) async throws -> Value {
        try await ask(Channels.DeckitMods.quit, ["id": .string(id)])
    }

    public func relaunch(_ id: String) async throws -> Value {
        try await ask(Channels.DeckitMods.relaunch, ["id": .string(id)])
    }

    public func pin(_ interface: String, _ mod: String? = nil) async throws -> Value {
        let mod = mod.map(JSONValue.string) ?? .null
        return try await ask(Channels.DeckitMods.pin, ["interface": .string(interface), "mod": mod])
    }

    public func usage(_ id: String) async throws -> Value {
        try await ask(Channels.DeckitMods.usage, ["id": .string(id)])
    }

    public func restart() async throws -> Value {
        try await ask(Channels.DeckitRuntime.restart)
    }

    public func folders() async throws -> Value {
        try await ask(Channels.DeckitRuntime.folders)
    }

    // `listener` hears that what `list()`, `runs()` or `interfaces()` answer may have changed, once for each change the
    // app tells in one go, until its off or the lifecycle's end.
    public func onChange(_ listener: @escaping @MainActor () -> Void) throws -> Off {
        guard handle.granted.contains("deckit.mods") else {
            throw DeckitError.call("NOT_PERMITTED", "\(handle.id) does not have the deckit.mods permission")
        }
        if !isWatched {
            try handle.tell(Channels.DeckitMods.watchMods, [:])
            isWatched = true
        }
        next += 1
        let id = next
        listeners[id] = listener

        return Off { [weak self] in self?.listeners[id] = nil }
    }

    // MARK: - Internal
    func changed() {
        guard !isTelling else { return }
        isTelling = true
        Task { [weak self] in
            guard let self else { return }
            isTelling = false
            for listener in listeners.values {
                listener()
            }
        }
    }

    func cut() {
        listeners = [:]
    }

    // MARK: - Private
    private func ask(_ channel: Channel, _ body: [JSONName: JSONValue] = [:]) async throws -> Value {
        Value(try await handle.ask(channel, body))
    }
}
