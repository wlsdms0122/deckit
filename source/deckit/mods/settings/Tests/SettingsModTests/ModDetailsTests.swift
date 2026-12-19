//
//  ModDetailsTests.swift
//  SettingsModTests
//
//  Created by JSilver on 12/18/26.
//

import Testing
import DeckitKit
@testable import SettingsMod

struct ModDetailsTests {
    // MARK: - Public
    @Test("a row's details say what its manifest contributes, as the web's, and the styles its live run lays")
    func contributes() {
        let manifest = Value.object([
            "background": .bool(true),
            "fields": .object(["view": .object(["parent": .string("deckit/region")])]),
            "contributes": .object([
                "deckit/commands": .array([.object([:]), .object([:])]),
                "deckit/keys": .array([.object([:])]),
                "deckit/urls": .array([
                    .object(["scheme": .string("https")]),
                    .object(["scheme": .string("*")]),
                    .object(["scheme": .string("mailto"), "patterns": .array([.string("mailto:a@b")])])
                ])
            ]),
            "provides": .object(["deckit/notes": .object([:])])
        ])
        let summary = Value.object(["styles": .array([.string("*")])])
        let details = ModDetails(manifest: manifest, folder: nil, summary: summary)
        #expect(details.contributes == [
            "view", "background", "2 commands", "1 key", "opens https: links", "opens every address links",
            "opens mailto:a@b links", "provides deckit/notes", "styles every page"
        ])
        #expect(ModDetails(manifest: nil, folder: nil).contributes.isEmpty)
    }

    @Test("a row's details list the permissions asked for, one the app does not give so, and its folder from ~")
    func permissionsAndLocation() {
        let manifest = Value.object(["permissions": .array([
            .object(["id": .string("files"), "name": .string("Files"), "reason": .string("To open notes")]),
            .object(["id": .string("camera"), "reason": .string("To scan"), "usable": .bool(false)]),
            .object(["name": .string("No Id")])
        ])])
        let details = ModDetails(manifest: manifest, folder: "/home/one/mods/note", home: "/home/one")
        #expect(details.permissions.map(\.id) == ["files", "camera"])
        #expect(details.permissions.map(\.isUsable) == [true, false])
        #expect(details.permissions.first?.reason == "To open notes")
        #expect(details.location == "~/mods/note")
        #expect(ModDetails(manifest: nil, folder: "/elsewhere/x", home: "/home/one").location == "/elsewhere/x")
    }

    @Test("a mod's row carries its details from the list's entry, its folder too")
    func row() {
        let entry = Value.object([
            "id": .string("note"),
            "folder": .string("/somewhere/note"),
            "mod": .object(["contributes": .object(["deckit/configuration": .array([.object([:])])])])
        ])
        let rows = ModRow.rows(.array([entry]))
        #expect(rows.first?.details.contributes == ["1 setting"])
        #expect(rows.first?.details.location == "/somewhere/note")
    }
}
