//
//  TabView.swift
//  DeckitWeb
//
//  Created by JSilver on 12/4/26.
//

import WebKit

// A web page's view, telling of the mouse's button pressed in it and of the keyboard it takes, and holding whether
// its last press or key has opened a window.
final class TabView: WKWebView {
    // MARK: - Property
    var pressed: () -> Void = {}
    var focused: () -> Void = {}
    private var unspent = false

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
}
