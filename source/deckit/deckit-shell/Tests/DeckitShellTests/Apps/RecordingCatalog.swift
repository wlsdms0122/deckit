//
//  RecordingCatalog.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
@testable import Deckit
import DeckitSystem
@testable import DeckitShell

// Deckit as the shell's tests stand it in: the mods it lists, each with the fields its manifest writes and the
// permissions it is granted, `broken` those that do not load, the icon file each answers and the other files of each
// bundle by "mod/path", no run, a launch refused as `refusal` says, and what was launched and quit. `change()` tells
// the listener the shell handed it.
@MainActor
final class RecordingCatalog: ModsCatalog {
    // MARK: - Property
    var ids: [String] = []
    var fields: [String: [JSONName: JSONValue]] = [:]
    var granted: [String: [String]] = [:]
    var broken: Set<String> = []
    var icons: [String: String] = [:]
    var files: [String: String] = [:]
    var refusal: CallError?
    private(set) var launched: [String] = []
    private(set) var quit: [String] = []
    private var listener: () -> Void = {}

    // MARK: - Initializer
    init() {}

    // MARK: - Public
    func list() async throws -> [Mod] {
        ids.map(mod)
    }

    func readFile(_ path: String, in mod: String) async throws -> String? {
        path == "icon.svg" ? icons[mod] : files["\(mod)/\(path)"]
    }

    func runs() async throws -> [(run: ModRun, page: (any Page)?)] {
        []
    }

    func launch(_ id: String) async throws {
        if let refusal { throw refusal }
        launched.append(id)
    }

    func quit(_ id: String) async throws {
        quit.append(id)
    }

    func onChange(_ listener: @escaping () -> Void) async throws -> () -> Void {
        self.listener = listener
        return {}
    }

    func change() {
        listener()
    }

    // MARK: - Private
    private func mod(_ id: String) -> Mod {
        var fields = fields[id] ?? [:]
        if icons[id] != nil { fields["icon"] = .string("icon.svg") }
        let folder = URL(filePath: "/mods/\(id)")
        let manifest = Manifest(
            id: id,
            namesID: true,
            name: id.uppercased(),
            version: nil,
            api: nil,
            main: nil,
            background: nil,
            provides: [:],
            uses: [:],
            permissions: (granted[id] ?? []).map { permission in
                PermissionRequest(
                    id: permission,
                    reason: "",
                    permission: Permission(id: permission, name: permission, description: "")
                )
            },
            contributes: [:],
            fields: fields
        )
        return Mod(
            manifest: manifest,
            folder: folder,
            data: folder,
            installed: true,
            shipped: false,
            system: false,
            problem: broken.contains(id) ? CallError("no main.js") : nil,
            hides: [],
            revision: id,
            uses: [],
            entry: nil
        )
    }
}
