//
//  PageMaking.swift
//  DeckitApp
//
//  Created by JSilver on 12/6/26.
//

import AppKit
import Deckit
import DeckitSystem
import DeckitWeb

// Makes each mod's page with the app's script and reader, in its data store, in a window off the screen that is never
// shown, until the shell lays it on its stage, its dialogs asked of `dialogs`. `open` are those not gone.
@MainActor
final class PageMaking: PageMaker {
    // MARK: - Property
    private let storage: ModStorage
    private let script: String
    private let reader: String
    private let window: NSWindow
    private let dialogs: PageDialogs
    private var pages: [ModPage] = []
    var open: [ModPage] {
        pages.filter { page in !page.isGone }
    }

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
        pages.removeAll { page in page.isGone }
        pages.append(page)

        return page
    }

    // MARK: - Private
}
