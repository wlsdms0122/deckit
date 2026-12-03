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

// The theme every page the shell draws in wears: the host app's theme and the person's fonts, each null until it is
// given. Each document asks for it as it starts (`setup`), and is told each new one in place (`change`) until it ends.
@MainActor
public final class Theme {
    // MARK: - Property
    private var theme: JSONValue = .null
    private var fonts: JSONValue = .null
    private var pages: [ObjectIdentifier: any Page] = [:] // the pages that asked for the theme
    private var channels: LayerChannels?

    // MARK: - Initializer
    init() {}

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

    // The host app's theme, told to every page that wears the one before.
    public func set(_ next: JSONValue) {
        guard next != theme else { return }
        theme = next
        tell()
    }

    // The person's fonts, worn as the theme is.
    public func setFonts(_ next: JSONValue) {
        guard next != fonts else { return }
        fonts = next
        tell()
    }

    // MARK: - Private
    private var told: JSONValue { .object(["theme": theme, "fonts": fonts]) }

    private func tell() {
        for page in pages.values { try? channels?.tell(page, on: Channels.ShellTheme.change, told) }
    }
}
