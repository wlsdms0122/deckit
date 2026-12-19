//
//  ModSettingsTests.swift
//  SettingsModTests
//
//  Created by JSilver on 12/19/26.
//

import Testing
import DeckitKit
@testable import SettingsMod

struct ModSettingsTests {
    // MARK: - Property
    private let fonts = InstalledFonts(families: ["Helvetica", "Menlo", "Monaco"], monospaced: ["Menlo", "Monaco"])

    // MARK: - Public
    @Test
    func picksAControlByKind() {
        let kinds = [
            Value.object(["key": .string("wrap"), "type": .string("boolean")]),
            .object(["key": .string("minimap"), "type": .string("string"), "oneOf": oneOf(["always", "never"])]),
            .object([
                "key": .string("mode"),
                "type": .string("string"),
                "oneOf": oneOf(["a long one", "another long one"])
            ]),
            .object(["key": .string("font"), "type": .string("string"), "choices": .string("monospacedFonts")]),
            .object(["key": .string("size"), "type": .string("number")]),
            .object(["key": .string("name"), "type": .string("string")])
        ].map { entry in setting(entry, .null).kind }
        #expect(kinds == [.toggle, .segmented, .select, .select, .stepper, .field])
    }

    @Test
    func drawsAFaceNotInstalledAsTheDefault() {
        let entry = Value.object([
            "key": .string("font"),
            "type": .string("string"),
            "choices": .string("monospacedFonts"),
            "default": .string("Menlo")
        ])
        #expect(setting(entry, .string("Courier")).value == .string("Menlo"))
        #expect(setting(entry, .string("Monaco")).value == .string("Monaco"))
        #expect(setting(entry, .null).options.map(\.label) == ["Default", "Menlo", "Monaco"])
    }

    @Test
    func leavesANumberWithNoDefaultUnsetFromWhatItInherits() {
        let entry = Value.object([
            "key": .string("fontSize"),
            "type": .string("number"),
            "title": .string("Font size"),
            "minimum": .number(10),
            "unit": .string(" px"),
            "inherits": .string("textSize")
        ])
        let unset = setting(entry, .null)
        #expect(unset.isUnsettable && unset.inherited == 15 && unset.label == "Font size" && unset.unit == " px")
        let given = setting(
            .object(["key": .string("tab"), "type": .string("number"), "default": .number(4)]),
            .number(2)
        )
        #expect(!given.isUnsettable && given.value == .number(2) && given.label == "tab")
    }

    @Test
    func groupsEachModsSettings() {
        let listed = Value.object([
            "mods": .array([
                .object([
                    "mod": .object(["id": .string("editor"), "name": .string("Editor")]),
                    "items": .array([
                        .object([
                            "entry": .object(["key": .string("wrap"), "type": .string("boolean")]),
                            "value": .bool(true)
                        ])
                    ])
                ])
            ])
        ])
        let groups = ModSettingsGroup.groups(listed, fonts: fonts, textSize: 15)
        #expect(groups.map(\.name) == ["Editor"])
        #expect(groups.first?.settings.first?.value == .bool(true))
        #expect(ModSettingsGroup.groups(nil, fonts: fonts, textSize: 15).isEmpty)
    }

    @Test
    func placesEachButtonAfterTheSettingItNames() {
        let wrap = setting(.object(["key": .string("wrap"), "type": .string("boolean")]), .bool(true))
        let given = [
            Value.object(["button": .string("Reset"), "value": .string("reset")]),
            .object(["button": .string("Check"), "value": .string("check"), "after": .string("wrap")]),
            .object(["button": .string(""), "value": .string("none")]),
            .object(["button": .string("Nothing")])
        ]
        let buttons = given.enumerated().compactMap { index, button in ModSetting(button: button, at: index) }
        let groups = ModSettingsGroup.groups(
            [ModSettingsGroup(id: "editor", name: "Editor", settings: [wrap])],
            buttons: ["editor": buttons, "notes": [buttons[0]]],
            nameOf: { mod in mod == "notes" ? "Notes" : mod }
        )
        #expect(groups.map(\.name) == ["Editor", "Notes"])
        #expect(groups.first?.settings.map(\.label) == ["wrap", "Check", "Reset"])
        #expect(groups.first?.settings.last?.kind == .button)
        #expect(groups.first?.settings.last?.value == .string("reset"))
    }

    @Test
    func saysARefusalAsTheWebDoes() {
        #expect(ModSettingAnswer.refused("Too big.").text == "Not changed: Too big.")
        #expect(ModSettingAnswer.refused("Too big").isFailed)
    }

    // MARK: - Private
    private func setting(_ entry: Value, _ value: Value) -> ModSetting {
        ModSetting(entry: entry, value: value, fonts: fonts, textSize: 15)
    }

    private func oneOf(_ values: [String]) -> Value {
        .array(values.map { value in .object(["const": .string(value)]) })
    }
}
