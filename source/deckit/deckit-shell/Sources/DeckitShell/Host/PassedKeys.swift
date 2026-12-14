//
//  PassedKeys.swift
//  DeckitShell
//
//  Created by JSilver on 12/14/26.
//

import AppKit
import DeckitWeb

// The page of every view, `keys`, but that a key down a web page laid in a page did not handle goes first to the page
// its element is in and on up (WebPages.passOn), and only one none of them takes to `keys`, then to the app's menu.
@MainActor
final class PassedKeys: HostPage {
    // MARK: - Property
    // The web pages laid in pages.
    weak var web: WebPages?

    private let keys: any HostPage

    // MARK: - Initializer
    init(keys: any HostPage) {
        self.keys = keys
    }

    // MARK: - Public
    func pressed(_ event: NSEvent) -> Bool {
        keys.pressed(event)
    }

    func unhandled(_ event: NSEvent, source: String?) -> Bool {
        let keys = keys
        guard let view = event.window?.firstResponder as? NSView, let web else {
            return keys.unhandled(event, source: source)
        }
        let passed = web.passOn(event, from: view) { event in
            guard !keys.unhandled(event, source: source) else { return }
            _ = NSApp.mainMenu?.performKeyEquivalent(with: event)
        }

        return passed || keys.unhandled(event, source: source)
    }

    func pointed(_ event: NSEvent) {
        keys.pointed(event)
    }
}
