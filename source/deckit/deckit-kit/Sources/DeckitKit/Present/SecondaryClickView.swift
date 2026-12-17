//
//  SecondaryClickView.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import AppKit

// A view that takes a press of the secondary button only, every other event going to what lies under it, and tells
// `press` where the press fell, in its points from its top left. It opens no menu of its own.
final class SecondaryClickView: NSView {
    // MARK: - Property
    var press: (CGPoint) -> Void

    override var isFlipped: Bool { true }

    // MARK: - Initializer
    init(press: @escaping (CGPoint) -> Void) {
        self.press = press
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    // MARK: - Public
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let type = NSApp.currentEvent?.type, type == .rightMouseDown || type == .rightMouseUp else { return nil }
        return super.hitTest(point)
    }

    override func rightMouseDown(with event: NSEvent) {
        press(convert(event.locationInWindow, from: nil))
    }

    override func rightMouseUp(with event: NSEvent) {}

    override func menu(for event: NSEvent) -> NSMenu? {
        nil
    }
}
