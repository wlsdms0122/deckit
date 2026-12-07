//
//  Theme.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire
import DeckitSystem

// The theme every page the shell draws in wears: the host app's look, light or dark as the machine's appearance is,
// and the person's fonts. Each document asks for it as it starts (`setup`), and is told each new one in place
// (`change`) until it ends.
@MainActor
final class Theme {
    // MARK: - Property
    // The look of each appearance, as the kit reads a theme: its ground, its text, its border and its font.
    static let looks: [Bool: JSONValue] = Token.theme.mapValues { look in
        .object(Dictionary(uniqueKeysWithValues: look.map { name, value in (JSONName(name), JSONValue.string(value)) }))
    }

    // `onChange()` hears each new look or fonts.
    var onChange: () -> Void = {}
    private(set) var dark: Bool

    private let screen: any MachineScreen
    private let fonts: Fonts
    private var pages: [ObjectIdentifier: any Page] = [:] // the pages that asked for the theme
    private var channels: LayerChannels?

    // MARK: - Initializer
    init(screen: any MachineScreen, fonts: Fonts) {
        self.screen = screen
        self.fonts = fonts
        dark = screen.dark
        screen.appearance { [weak self] in self?.turned() }
        fonts.onChange = { [weak self] in self?.tell() }
    }

    // MARK: - Public
    func bind(_ channels: LayerChannels) throws {
        self.channels = channels
        try channels.answer(Channels.ShellTheme.setup) { [weak self] _, page in
            guard let self else { throw CallError("the shell has ended") }
            let key = ObjectIdentifier(page)
            if pages[key] == nil {
                pages[key] = page
                channels.whenEnds(page) { [weak self] _ in self?.pages[key] = nil }
            }
            return told
        }
    }

    // MARK: - Private
    private var told: JSONValue { .object(["theme": Self.looks[dark] ?? .null, "fonts": fonts.now]) }

    // A new look goes to every page that wears the one before.
    private func turned() {
        guard screen.dark != dark else { return }
        dark = screen.dark
        tell()
    }

    private func tell() {
        onChange()
        for page in pages.values { try? channels?.tell(page, on: Channels.ShellTheme.change, told) }
    }
}
