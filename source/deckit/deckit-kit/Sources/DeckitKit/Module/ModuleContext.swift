//
//  ModuleContext.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import DeckitWire

// What a module is handed: its mod's id and data folder, `emit`, which the mod's page hears from the module, `files`,
// and `page`, the window the mod's page is in.
public struct ModuleContext: Sendable {
    // MARK: - Property
    public let id: String
    // The mod's data folder, where anything a module keeps goes; it is not there until the module makes it.
    public let data: String
    public let files = Files()
    public let page: Page

    private let connection: Connection

    // MARK: - Initializer
    init(id: String, data: String, connection: Connection) {
        self.id = id
        self.data = data
        self.page = Page(connection: connection)
        self.connection = connection
    }

    // MARK: - Public
    public func emit(_ name: String, _ args: Value...) {
        connection.send(
            .tell(channel: ModuleChannel.emit, body: .object(["name": .string(name), "args": .array(args.map(\.json))]))
        )
    }

    // MARK: - Private
}
