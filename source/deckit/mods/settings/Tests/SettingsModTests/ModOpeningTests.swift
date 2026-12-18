//
//  ModOpeningTests.swift
//  SettingsModTests
//
//  Created by JSilver on 12/18/26.
//

import Testing
import DeckitKit
@testable import SettingsMod

struct ModOpeningTests {
    // MARK: - Property
    private let schemes = Value.array([
        .object([
            "scheme": .string("https"),
            "chosen": .object(["mod": .string("browser")]),
            "mods": .array([
                .object(["mod": .object(["id": .string("browser")])]),
                .object(["mod": .object(["id": .string("editor")])])
            ])
        ]),
        .object([
            "scheme": .string("file"),
            "chosen": .object(["system": .bool(true)]),
            "mods": .array([.object(["mod": .object(["id": .string("editor")])])])
        ]),
        .object([
            "scheme": .string("*"),
            "mods": .array([.object(["mod": .object(["id": .string("browser")])])])
        ])
    ])

    // MARK: - Public
    @Test
    func `a mod's openings tell its turn and a scheme opened outside the app`() {
        let openings = ModOpening.openings(of: "editor", in: schemes)

        #expect(openings.map(\.text) == ["https: · offered 2nd", "file: · opens outside the app"])
        #expect(openings.map(\.isOutside) == [false, true])
        #expect(ModOpening.openings(of: "browser", in: schemes).map(\.text) == [
            "https: · offered 1st",
            "Every other scheme · offered 1st"
        ])
    }

    @Test
    func `a row's details hold its openings and a main process module that did not start`() {
        let list = Value.array([.object(["id": .string("editor"), "mod": .object(["name": .string("Editor")])])])
        let details = ModRow.rows(list, schemes: schemes)[0].details
        let failed = ModDetails(manifest: nil, folder: nil, mainProcessFailure: "no file")

        #expect(details.openings.map(\.id) == ["https", "file"])
        #expect(details.failure.isEmpty)
        #expect(failed.failure == "A main process module did not start")
    }
}
