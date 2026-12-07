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
    // The core initialized in deckit's folder (`Core.initialize`), said in the log, then the mods loaded.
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
        await loadMods()
        return result
    }

    // MARK: - Private
    // What the app ships installed, then the mods read. Mods the core could not read are none, and the log says why.
    private func loadMods() async {
        do {
            for report in try await core.installShipped() {
                if let problem = report.problem {
                    log.warn("\(report.outcome) \(report.id): \(problem)")
                } else {
                    log.info("\(report.outcome) \(report.id)")
                }
            }
            for mod in try await core.readCatalog() {
                guard let problem = mod.problem else { continue }
                log.warn("mod \(mod.manifest.id) not loaded: \(CallError(problem).message)")
            }
        } catch {
            log.error("the mods were not read: \(error)")
        }
    }
}
