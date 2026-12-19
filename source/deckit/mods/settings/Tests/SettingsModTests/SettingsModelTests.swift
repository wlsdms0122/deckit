//
//  SettingsModelTests.swift
//  SettingsModTests
//
//  Created by JSilver on 12/18/26.
//

import Testing
import DeckitKit
@testable import SettingsMod

@MainActor
struct SettingsModelTests {
    // MARK: - Public
    @Test("the sections are laid in the web's order, each held by the id the table of contents goes to")
    func sectionsInOrder() {
        let titles = SettingsSection.allCases.map(\.title)
        #expect(titles == ["Mods", "Activity", "General", "Mod Settings", "URL Schemes", "Interfaces", "Keyboard"])
        #expect(SettingsSection(rawValue: SettingsSection.urlSchemes.contents.id) == .urlSchemes)
    }

    @Test("each service is held by its interface while it is connected")
    func servicesHeld() {
        let services = SettingsServices()
        var heard: [SettingsService] = []
        services.onChange = { heard.append($0) }
        #expect(SettingsService.allCases.map(\.interface).contains("deckit/configuration"))
        services.connect(.keys, .object([:]))
        #expect(services.exports(of: .keys) != nil)
        #expect(services.exports(of: .urls) == nil)
        services.disconnect(.keys)
        #expect(services.exports(of: .keys) == nil)
        #expect(heard == [.keys, .keys])
    }

    @Test("a mod's buttons are kept until its connection ends")
    func buttonsKept() {
        let buttons = SettingsButtons()
        buttons.set(.array([.string("one")]), of: "note")
        #expect(buttons.byMod["note"] != nil)
        buttons.remove(of: "note")
        #expect(buttons.byMod.isEmpty)
    }

    @Test("a font kept that is not installed is offered, labeled, and Default leaves the font to the app")
    func fontChoices() {
        let fonts = GeneralFonts(families: ["Menlo"], text: "Inter", size: 14)
        #expect(fonts.choices.map(\.label) == ["Default", "Menlo", "Inter (not available)"])
        #expect(fonts.chosen == "Inter")
        #expect(fonts.choosing(text: GeneralFonts.defaultChoice) == TextFonts(text: nil, size: 14))
        #expect(GeneralFonts(families: ["Menlo"], text: nil, size: 13).chosen == GeneralFonts.defaultChoice)
    }

    @Test("a size is kept in the sizes the shell takes, the font as it is")
    func sizeKept() {
        let fonts = GeneralFonts(families: [], text: "Menlo", size: 14)
        #expect(fonts.choosing(size: 30) == TextFonts(text: "Menlo", size: 22))
        #expect(fonts.choosing(size: 12) == TextFonts(text: "Menlo", size: 12))
    }
}
