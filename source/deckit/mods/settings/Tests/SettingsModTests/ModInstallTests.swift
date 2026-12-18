//
//  ModInstallTests.swift
//  SettingsModTests
//
//  Created by JSilver on 12/18/26.
//

import Testing
import DeckitKit
@testable import SettingsMod

struct ModInstallTests {
    // MARK: - Property
    private let quiet = ModInstallPlan(
        folder: "/mods/clock",
        answer: .object(["id": .string("clock"), "name": .string("Clock"), "version": .string("1.0.0")])
    )
    private let replacing = ModInstallPlan(
        folder: "/mods/editor",
        answer: .object([
            "id": .string("editor"),
            "name": .string("Editor"),
            "version": .string("2.0.0"),
            "replaces": .bool(true),
            "permissions": .array([.object(["id": .string("network")])])
        ])
    )
    private let unmet = ModInstallPlan(
        folder: "/mods/notes",
        answer: .object([
            "name": .string("Notes"),
            "dependencies": .array([
                .object([
                    "id": .string("editor"),
                    "requirement": .string("^2.0.0"),
                    "installed": .string("1.4.0"),
                    "satisfied": .bool(false)
                ]),
                .object(["id": .string("sync"), "requirement": .string("^1.0.0"), "satisfied": .bool(false)])
            ])
        ])
    )

    // MARK: - Public
    @Test func plansSplitAsTheWebDoes() {
        let refused = ModInstallPlan(folder: "/picked/photos", problem: "no manifest.toml in /picked/photos")
        let install = ModInstall([quiet, refused, unmet])

        #expect(install.installing == [quiet])
        #expect(install.unmet == [unmet])
        #expect(install.question == nil)
        #expect(install.refusedText() == "photos is not a mod folder: it has no manifest.toml.")
        #expect(
            install.unmetText { id in id == "editor" ? "Editor" : id }
                == "Could not install Notes: it needs Editor ^2.0.0 (1.4.0 is installed) and sync ^1.0.0 "
                + "(not installed). Install them first."
        )
    }

    @Test func aModReplacedIsAsked() throws {
        let question = try #require(ModInstall([replacing]).question)

        #expect(question.title == "Replace Editor?")
        #expect(question.message == "It replaces the installed Editor. What it stored is kept.")
        #expect(question.confirm == "Replace")
        #expect(question.asking.map(\.nameAndVersion) == ["Editor 2.0.0"])
        #expect(question.hasNote)
        #expect(ModInstall([quiet, replacing]).question?.title == "Install 2 mods?")
    }

    @Test @MainActor func foldersChosenArePlanned() async {
        let plans = await ModInstall.plans(["/mods/clock", "/picked/photos"]) { folder in
            guard folder == "/mods/clock" else { throw SettingsError(message: "no manifest.toml in /picked/photos") }
            return .object(["name": .string("Clock")])
        }

        #expect(plans.map(\.name) == ["Clock", ""])
        #expect(plans.map(\.problem) == ["", "no manifest.toml in /picked/photos"])
    }

    @Test func dependenciesSayWhatIsInstalled() {
        #expect(unmet.dependencies.map(\.state) == ["1.4.0 installed", "Not installed"])
        #expect(unmet.isAsking)
        #expect(!quiet.isAsking)
    }

    @Test func removalSaysWhatIsKept() {
        let stored = ModRemoval(
            id: "editor",
            name: "Editor",
            usage: ModUsage(.object(["records": .object(["count": .number(2)]), "kept": .array([.string("shell")])]))
        )
        let empty = ModRemoval(id: "clock", name: "Clock", usage: ModUsage(nil))

        #expect(stored.title == "Remove Editor?")
        #expect(stored.hasData)
        #expect(stored.message.first?.hasPrefix("This deletes the mod's code. Its 2 records and window frames") == true)
        #expect(!empty.hasData)
        #expect(empty.message.first == "This deletes the mod's code. It has nothing stored.")
        #expect(ModRemoval.removed("Editor", erased: true) == "Removed Editor and its data.")
    }
}
