//
//  Configuration.swift
//  DeckitApp
//
//  Created by JSilver on 12/6/26.
//

import CryptoKit
import Foundation
import Deckit

// Deckit.app's configuration of deckit: the mods it ships, from the bundle's resources, and its data folder.
struct Configuration {
    // MARK: - Property
    // `data` is the folder DECKIT_DATA names, else the app's own in Application Support; `id`, which names what deckit
    // and WebKit keep, is that folder's own where DECKIT_DATA names it, and `home` deckit's folder in it.
    let data: URL
    let id: String
    let home: URL?
    // The built library (`deckit/`) and the page scripts beside it.
    let resources: URL

    // The mods Deckit ships, `config/ships.json` in the resources, in the order they take until the person changes it.
    // Each is a system mod.
    var ship: [ShippedMod] {
        get throws {
            let listed = resources.appending(path: "config/ships.json", directoryHint: .notDirectory)
            let ids = try JSONDecoder().decode([String].self, from: Data(contentsOf: listed))
            let mods = resources.appending(path: "deckit/mods", directoryHint: .isDirectory)

            return ids.map { id in
                ShippedMod(folder: mods.appending(path: id, directoryHint: .isDirectory), system: true)
            }
        }
    }

    // MARK: - Initializer
    init(environment: [String: String], resources: URL) {
        self.resources = resources
        if let named = environment["DECKIT_DATA"] {
            let named = URL(filePath: named, directoryHint: .notDirectory).standardizedFileURL
            let path = named.path(percentEncoded: false)
            let data = URL(filePath: path, directoryHint: .isDirectory)
            let hash = Insecure.SHA1.hash(data: Data(path.utf8))
            self.data = data
            id = "deckit-" + hash.map { String(format: "%02x", $0) }.joined().prefix(12)
            home = data.appending(path: "deckit", directoryHint: .isDirectory)
        } else {
            data = URL.applicationSupportDirectory.appending(path: "Deckit", directoryHint: .isDirectory)
            id = "deckit"
            home = nil
        }
    }

    // MARK: - Public
    // MARK: - Private
}
