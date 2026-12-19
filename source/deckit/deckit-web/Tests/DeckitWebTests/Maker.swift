//
//  Maker.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/3/26.
//

import AppKit
import Foundation
import Testing
import Deck
import Deckit
import DeckitWire
import DeckitSystem
@testable import DeckitWeb

// Makes each mod's page with page.js, in a window off screen that is never shown.
@MainActor
final class Maker: PageMaker {
    private let key: String
    private let script: String
    private let window: NSWindow
    private var pages: [ModPage] = []

    init(key: String, script: String) {
        self.key = key
        self.script = script
        NSApplication.shared.setActivationPolicy(.prohibited)
        window = NSWindow(
            contentRect: NSRect(x: -10000, y: -10000, width: 400, height: 300),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
    }

    func page(for mod: Mod) -> any Page {
        let id = mod.manifest.id
        let page = ModPage(
            mod: id,
            folder: mod.folder,
            store: ModPage.store(key: key, name: "deckit:test:deckit://\(id).mod"),
            script: script
        )
        window.contentView?.addSubview(page.view)
        pages.append(page)

        return page
    }

    func close() {
        for page in pages { page.close() }
        pages = []
    }
}
