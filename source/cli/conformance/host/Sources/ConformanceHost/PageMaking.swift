//
//  PageMaking.swift
//  ConformanceHost
//
//  Created by JSilver on 12/3/26.
//

import AppKit
import Deckit
import DeckitSystem
import DeckitWeb

// Makes each mod's page with the host's script and reader, in its data store, in a window off the screen that is never
// shown, until the host shows the page in a window of its own, its dialogs asked of `dialogs`.
@MainActor
final class PageMaking: PageMaker {
    // MARK: - Property
    private let storage: ModStorage
    private let script: String
    private let reader: String
    private let window: NSWindow
    private let dialogs: PageDialogs

    // MARK: - Initializer
    init(storage: ModStorage, script: String, reader: String, dialogs: PageDialogs) {
        self.storage = storage
        self.script = script
        self.reader = reader
        self.dialogs = dialogs
        window = NSWindow(
            contentRect: NSRect(x: -10000, y: -10000, width: 400, height: 300),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
    }

    // MARK: - Public
    func page(for mod: Mod) -> any Page {
        let id = mod.manifest.id
        let page = ModPage(mod: id, folder: mod.folder, store: storage.store(of: id), script: script, reader: reader)
        page.dialogs = dialogs
        window.contentView?.addSubview(page.view)

        return page
    }

    // MARK: - Private
}
