//
//  Style.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire
import DeckitSystem

// The styles each page the shell draws in wears, in order, the last winning: each document asks for them as it starts
// (`current`). No mod's styles are read here, so every page wears none.
@MainActor
final class Style {
    // MARK: - Public
    func bind(_ channels: LayerChannels) throws {
        try channels.answer(Channels.ShellStyle.current) { _, _ in .array([]) }
    }
}
