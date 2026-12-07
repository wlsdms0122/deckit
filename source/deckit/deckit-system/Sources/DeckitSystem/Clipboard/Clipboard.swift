//
//  Clipboard.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import DeckitWire

// What is copied on the machine, read and written for the mod in the page that asks, as the channels' guards let it.
@MainActor
public final class Clipboard {
    // MARK: - Property
    // MARK: - Initializer
    public init(passage: Passage, machine: any MachineClipboard) {
        passage.declare([Channels.DeckitClipboard.readText, Channels.DeckitClipboard.writeText])
        passage.answer(Channels.DeckitClipboard.readText) { _, _ in .string(machine.readText()) }
        passage.answer(Channels.DeckitClipboard.writeText) { payload, _ in
            machine.writeText(payload["text"]?.text ?? "")
            return .null
        }
    }

    // MARK: - Public
    // MARK: - Private
}
