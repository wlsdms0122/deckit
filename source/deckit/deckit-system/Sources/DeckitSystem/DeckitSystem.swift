//
//  DeckitSystem.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import Deckit

// Deckit's services in the app's process: its folder, its log and the core.
public final class DeckitSystem: Sendable {
    // MARK: - Property
    public let home: Home
    public let log: Log
    public let core = Core()

    // MARK: - Initializer
    // `id` names what deckit keeps, `home` is deckit's folder where one is given, and `user` the person's home folder.
    public init(id: String = "deckit", home: URL? = nil, user: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.home = Home(folder: home, id: id, user: user)
        log = Log(folder: self.home.logs, name: id)
    }

    // MARK: - Public
    // The core initialized in deckit's folder (`Core.initialize`), said in the log.
    public func start(
        ship: [ShippedMod],
        sources: [URL],
        api: Version,
        permissions: [Permission],
        fields: [String]
    ) async throws -> InitializeResult {
        let result = try await core.initialize(
            home: home.folder,
            ship: ship,
            sources: sources,
            api: api,
            permissions: permissions,
            fields: fields
        )
        log.info("start, the core in \(home.folder.path(percentEncoded: false))")
        return result
    }

    // MARK: - Private
}
