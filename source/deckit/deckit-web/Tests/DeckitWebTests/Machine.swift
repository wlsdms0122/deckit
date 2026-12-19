//
//  Machine.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/19/26.
//

import DeckitSystem

// The machine opening outside the app, which keeps what it was handed instead, and its clipboard's text.
@MainActor
final class Machine: MachineOpening, MachineClipboard {
    private(set) var opened: [String] = []
    var text = ""

    func readText() -> String {
        text
    }

    func writeText(_ text: String) {
        self.text = text
    }

    func open(web address: String, activates: Bool) async throws {
        opened.append(address)
    }

    func open(file path: String, activates: Bool) async throws {
        opened.append(path)
    }

    func app(for address: String) -> String {
        address.hasPrefix("zoommtg:") ? "zoom.us" : ""
    }

    func open(app address: String) async throws {
        opened.append(address)
    }
}
