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
// is attached, and each new look of the machine's appearance told to the pages that wear one.
@Suite("Theme")
@MainActor
struct ThemeTests {
    // MARK: - Property
    private let identity = Identity()
    private let page = ModPage()
    private let passage: Passage
    private let machine = RecordingMachine()
    private let attach: Attach

    // MARK: - Initializer
    init() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "theme-tests-\(UUID().uuidString)")
        passage = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        attach = Attach(
            folders: RecordingMachine(),
            reveal: RecordingMachine(),
            floating: machine,
            keys: RecordingMachine(),
            stage: Stage()
        )
        try attach.bind(passage.layerChannels)
        page.listener = passage
        identity.add(page, mod: PageMod(id: "a", granted: []))
    }

    // MARK: - Test
    @Test("a page is answered the look of the appearance, no fonts and no styles")
    func setup() async {
        // When
        let theme = await page.ask(Channels.ShellTheme.setup.name, sync: true)
        let styles = await page.ask(Channels.ShellStyle.current.name, sync: true)

        // Then
        #expect(
            theme == .object(["value": Self.told(dark: false)])
                && styles == .object(["value": .array([])]),
            "a page is answered the look of the appearance, no fonts and no styles"
        )
    }

    @Test("a new appearance is told to a page that asked for the theme, once")
    func change() async {
        // Given
        _ = await page.ask(Channels.ShellTheme.setup.name, sync: true)
        _ = await page.ask(Channels.ShellTheme.setup.name, sync: true)

        // When
        machine.turn(dark: true)
        machine.turn(dark: true)

        // Then
        let change = JSONValue.object([
            "channel": .string(Channels.ShellTheme.change.name),
            "payload": Self.told(dark: true)
        ])
        #expect(
            page.told == [change],
            "a new appearance is told to a page that asked for the theme, once"
        )
    }

    @Test("a page whose document ended is told no new theme")
    func ended() async {
        // Given
        _ = await page.ask(Channels.ShellTheme.setup.name, sync: true)
        passage.page(page, ended: .replaced)

        // When
        machine.turn(dark: true)

        // Then
        #expect(page.told.isEmpty, "a page whose document ended is told no new theme")
    }

    @Test("fonts that are not ones are refused, and kept ones read back without what is not one")
    func fonts() {
        // Then
        #expect(
            Fonts.problemOf(["text": .string("Helvetica"), "size": .number(22)]) == nil
                && Fonts.problemOf(["text": .string(String(repeating: "a", count: 256))]) == nil
                && Fonts.problemOf(["text": .string(String(repeating: "a", count: 257))]) != nil
                && Fonts.problemOf(["text": .string("")]) != nil
                && Fonts.problemOf(["text": .string("a\u{7}")]) != nil
                && Fonts.problemOf(["size": .number(10)]) != nil
                && Fonts.problemOf(["size": .number(14.5)]) != nil
                && Fonts.problemOf(["size": .string("14")]) != nil
                && Fonts.keptOf(.object(["size": .number(30), "text": .string("Menlo"), "other": .bool(true)]))
                    == .object(["text": .string("Menlo")]),
            "fonts that are not ones are refused, and kept ones read back without what is not one"
        )
    }

    // MARK: - Private
    private static func told(dark: Bool) -> JSONValue {
        .object(["theme": Theme.looks[dark] ?? .null, "fonts": .object([:])])
    }
}
