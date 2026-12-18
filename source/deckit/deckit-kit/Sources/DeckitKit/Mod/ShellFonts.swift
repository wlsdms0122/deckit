//
//  ShellFonts.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import Deck
import DeckitWire

// `shell.fonts`: the machine's families, open to every mod, and the face and size of the app's text, set only with
// deckit.fonts as a page is. What is set reaches every view as a new look, through `shell.theme`.
@MainActor
public final class ShellFonts {
    // MARK: - Property
    private weak var handle: DeckitHandle?

    // MARK: - Initializer
    init(_ handle: DeckitHandle?) {
        self.handle = handle
    }

    // MARK: - Public
    // The machine's families, answered at once.
    public func installed() throws -> InstalledFonts {
        guard let handle else { throw DeckitError.call("ENDED", "the handle's lifecycle has ended") }
        return InstalledFonts(try handle.askSync(Channels.ShellFonts.installed, [:]))
    }

    // The app's text given `fonts`, a member left nil going back to the app's own, answered as the shell kept them.
    @discardableResult
    public func set(_ fonts: TextFonts) async throws -> TextFonts {
        guard let handle else { throw DeckitError.call("ENDED", "the handle's lifecycle has ended") }
        return TextFonts(try await handle.ask(Channels.ShellFonts.set, fonts.value))
    }
}
