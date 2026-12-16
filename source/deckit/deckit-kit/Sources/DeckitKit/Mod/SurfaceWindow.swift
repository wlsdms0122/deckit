//
//  SurfaceWindow.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import AppKit

// The borderless window a surface's content lives in, out of sight: it may become key, and `onChange` hears each time
// a view in it needs display.
@MainActor
final class SurfaceWindow: NSWindow {
    // MARK: - Property
    var onChange: (() -> Void)?
    // Whether a key went through every responder untaken, or was bound to no command, since it was last cleared.
    var missed = false
    override var canBecomeKey: Bool { true }
    override var viewsNeedDisplay: Bool {
        didSet {
            if viewsNeedDisplay { onChange?() }
        }
    }

    // MARK: - Public
    override func noResponder(for eventSelector: Selector) {
        missed = true
    }

    override func doCommand(by selector: Selector) {
        if selector == NSSelectorFromString("noop:") { missed = true }
        super.doCommand(by: selector)
    }
}
