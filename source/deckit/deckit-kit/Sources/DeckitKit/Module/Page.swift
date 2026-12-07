//
//  Page.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire

// The window the mod's page is in, as far as a preview or a dialog of the module's goes, asked of the app: Quick
// Look's panel over it, a dialog as a sheet on it (of the options, `title`, `message`, `buttonLabel`, `defaultPath`
// and `properties`), and whether it has closed since. What the app cannot answer, as while the page is hidden, throws
// its `ModuleError`.
public struct Page: Sendable {
    // MARK: - Property
    private let connection: Connection

    // MARK: - Initializer
    init(connection: Connection) {
        self.connection = connection
    }

    // MARK: - Public
    public func previewFile(_ file: String, _ title: String) async throws {
        _ = try await ask("previewFile", .string(file), .string(title))
    }

    public func closeFilePreview() async throws {
        _ = try await ask("closeFilePreview")
    }

    public func showOpenDialog(_ options: Value) async throws -> Value {
        try await ask("showOpenDialog", options)
    }

    public func showSaveDialog(_ options: Value) async throws -> Value {
        try await ask("showSaveDialog", options)
    }

    public func isClosed() async throws -> Bool {
        try await ask("isClosed") == .bool(true)
    }

    // MARK: - Private
    private func ask(_ member: String, _ args: Value...) async throws -> Value {
        let body: JSONValue = .object(["member": .string(member), "args": .array(args.map(\.json))])
        do {
            return Value(try await connection.ask(ModuleChannel.page, body))
        } catch let error as DeckitError {
            throw ModuleError(kind: error.kind, error.message)
        }
    }
}
