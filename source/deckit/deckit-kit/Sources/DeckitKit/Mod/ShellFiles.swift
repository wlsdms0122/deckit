//
//  ShellFiles.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import Deck
import DeckitWire

// `shell.dialogs`, `shell.reveal` and the files dropped on a mod: folders the person chooses in the shell's dialog,
// a file shown where it lies, and the paths dropped last on the mod or on its window `surface`.
@MainActor
public final class ShellFiles {
    // MARK: - Property
    private weak var handle: DeckitHandle?

    // MARK: - Initializer
    init(_ handle: DeckitHandle?) {
        self.handle = handle
    }

    // MARK: - Public
    // The folders the person chose, one unless `multiple`, none where they cancelled.
    public func chooseFolders(multiple: Bool = false, title: String? = nil, message: String? = nil) async throws
        -> [String]
    {
        var body: [JSONName: JSONValue] = ["multiple": .bool(multiple)]
        if let title { body["title"] = .string(title) }
        if let message { body["message"] = .string(message) }
        return Self.paths(try await ask(Channels.ShellFiles.chooseFolders, body))
    }

    // The file at `path`, an absolute one, shown where it lies; any other path shows nothing.
    public func reveal(_ path: String) async throws {
        _ = try await ask(Channels.ShellFiles.reveal, ["path": .string(path)])
    }

    // The paths dropped last on the mod, or on its window `surface`.
    public func dropped(surface: String? = nil) async throws -> [String] {
        let body: [JSONName: JSONValue] = if let surface { ["surface": .string(surface)] } else { [:] }
        return Self.paths(try await ask(Channels.ShellDrop.files, body))
    }

    // MARK: - Private
    static func paths(_ value: JSONValue) -> [String] {
        guard case let .array(values) = value else { return [] }
        return values.compactMap { value in
            guard case let .string(path) = value else { return nil }
            return path
        }
    }

    private func ask(_ channel: Channel, _ body: [JSONName: JSONValue]) async throws -> JSONValue {
        guard let handle else { throw DeckitError.call("ENDED", "the handle's lifecycle has ended") }
        return try await handle.ask(channel, body)
    }
}
