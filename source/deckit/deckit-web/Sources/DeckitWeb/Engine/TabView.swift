//
//  TabView.swift
//  DeckitWeb
//
//  Created by JSilver on 12/4/26.
//

import WebKit

// A web page's view, telling of the mouse's button pressed in it and of the keyboard it takes, and holding whether
// its last press or key has opened a window. It takes the keyboard only as it is given it or pressed: a site focusing
// its own element does not take it from the page the view is laid in.
final class TabView: WKWebView {
    // MARK: - Property
    var pressed: () -> Void = {}
    var focused: () -> Void = {}
    private var unspent = false
    private var given = false // whether the keyboard is being handed to it

    // MARK: - Lifecycle
    override func mouseDown(with event: NSEvent) {
        unspent = true
        pressed()
        super.mouseDown(with: event)
    }

    override func keyDown(with event: NSEvent) {
        unspent = true
        super.keyDown(with: event)
    }

    // Asked before the view with the keyboard gives it up: one refused here leaves the keyboard where it is.
    override var acceptsFirstResponder: Bool {
        (given || isPressed()) && super.acceptsFirstResponder
    }

    override func becomeFirstResponder() -> Bool {
        let became = super.becomeFirstResponder()
        if became { focused() }

        return became
    }

    // MARK: - Public
    // Whether a window may open: once for each press or key.
    func spend() -> Bool {
        defer { unspent = false }
        return unspent
    }

    // The keyboard handed to it, in its window.
    func take() {
        given = true
        window?.makeFirstResponder(self)
        given = false
    }

    // MARK: - Private
    // Whether the event under way is a press of the mouse in it.
    private func isPressed() -> Bool {
        guard let event = NSApp.currentEvent, event.window === window,
            [.leftMouseDown, .rightMouseDown, .otherMouseDown].contains(event.type),
            let content = window?.contentView,
            let hit = content.hitTest(content.convert(event.locationInWindow, from: nil))
        else {
            return false
        }

        return hit.isDescendant(of: self)
    }
}
