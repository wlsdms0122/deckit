//
//  Pasteboard.swift
//  DeckitApp
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import DeckitSystem

// The machine's general pasteboard, its text.
@MainActor
final class Pasteboard: MachineClipboard {
    // MARK: - Public
    func readText() -> String {
        NSPasteboard.general.string(forType: .string) ?? ""
    }

    func writeText(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
