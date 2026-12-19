//
//  FlippedView.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/19/26.
//

import AppKit

// The content of a window the shell lays a web page in, flipped as a surface view is.
final class FlippedView: NSView {
    // MARK: - Property
    override var isFlipped: Bool { true }
}
