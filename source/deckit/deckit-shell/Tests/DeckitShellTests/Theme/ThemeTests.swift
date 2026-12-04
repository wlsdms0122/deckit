//
//  ThemeTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Testing
import Deck
import DeckitWire
import DeckitSystem
@testable import DeckitShell

// The theme and the styles a page asks for as it starts, over the shell's channels bound in the passage as the shell
// is attached, and each new theme told to the pages that wear one.
@Suite("Theme")
@MainActor
struct ThemeTests {
    // MARK: - Property
    private let identity = Identity()
    private let page = ModPage()
    private let passage: Passage
    private let attach = Attach(
        folders: RecordingMachine(),
        reveal: RecordingMachine(),
        floating: RecordingMachine(),
        keys: RecordingMachine(),
        stage: Stage()
    )

    // MARK: - Initializer
    init() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "theme-tests-\(UUID().uuidString)")
        passage = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        try attach.bind(passage.layerChannels)
        page.listener = passage
        identity.add(page, mod: PageMod(id: "a", granted: []))
    }

    // MARK: - Test
    @Test("a page is answered no theme and no fonts until they are given, and no styles")
    func setup() async {
        // When
        let theme = await page.ask(Channels.ShellTheme.setup.name, sync: true)
        let styles = await page.ask(Channels.ShellStyle.current.name, sync: true)

        // Then
        #expect(
            theme == .object(["value": .object(["theme": .null, "fonts": .null])])
                && styles == .object(["value": .array([])]),
            "a page is answered no theme and no fonts until they are given, and no styles"
        )
    }

    @Test("a new theme and new fonts are told to a page that asked for the theme, once each")
    func change() async {
        // Given
        _ = await page.ask(Channels.ShellTheme.setup.name, sync: true)
        _ = await page.ask(Channels.ShellTheme.setup.name, sync: true)

        // When
        attach.theme.set(.object(["dark": .bool(true)]))
        attach.theme.set(.object(["dark": .bool(true)]))
        attach.theme.setFonts(.object(["size": .number(13)]))

        // Then
        let dark = JSONValue.object(["dark": .bool(true)])
        #expect(
            page.told == [
                Self.change(dark, .null),
                Self.change(dark, .object(["size": .number(13)]))
            ],
            "a new theme and new fonts are told to a page that asked for the theme, once each"
        )
    }

    @Test("a page whose document ended is told no new theme")
    func ended() async {
        // Given
        _ = await page.ask(Channels.ShellTheme.setup.name, sync: true)
        passage.page(page, ended: .replaced)

        // When
        attach.theme.set(.object(["dark": .bool(true)]))

        // Then
        #expect(page.told.isEmpty, "a page whose document ended is told no new theme")
    }

    // MARK: - Private
    private static func change(_ theme: JSONValue, _ fonts: JSONValue) -> JSONValue {
        .object([
            "channel": .string(Channels.ShellTheme.change.name),
            "payload": .object(["theme": theme, "fonts": fonts])
        ])
    }
}
