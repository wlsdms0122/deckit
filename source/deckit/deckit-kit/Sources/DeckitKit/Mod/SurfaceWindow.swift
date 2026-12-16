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
    override var canBecomeKey: Bool { true }
    override var viewsNeedDisplay: Bool {
        didSet {
            if viewsNeedDisplay { onChange?() }
        }
    }
}
