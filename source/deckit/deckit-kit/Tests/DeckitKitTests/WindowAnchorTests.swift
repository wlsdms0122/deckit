//
//  WindowAnchorTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import AppKit
import SwiftUI
import Testing
@testable import DeckitKit

// The anchors a surface's content marks: each at its rect in the content, in the order the views list them, told
// again as they move.
@Suite("WindowAnchor")
@MainActor
struct WindowAnchorTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    @Test("the anchors marked in a content are heard at their rects in it, in the views' order, and again as they move")
    func anchorsHeard() {
        var heard: [[WindowAnchorRect]] = []
        let state = AnchorWidth()
        let root = AnchoredRow(state: state)
            .coordinateSpace(.named(SurfaceReading.space))
            .onWindowAnchors { anchors in heard.append(anchors) }
        let window = Self.window(NSHostingView(rootView: root))
        defer { window.close() }

        #expect(heard.last == [
            WindowAnchorRect(id: "alpha", rect: CGRect(x: 0, y: 0, width: 40, height: 20), mod: "mod-a"),
            WindowAnchorRect(id: "beta", rect: CGRect(x: 40, y: 0, width: 60, height: 20), mod: "mod-b")
        ])

        state.width = 50
        Self.settle(window.contentView)
        #expect(heard.last == [
            WindowAnchorRect(id: "alpha", rect: CGRect(x: 0, y: 0, width: 50, height: 20), mod: "mod-a"),
            WindowAnchorRect(id: "beta", rect: CGRect(x: 50, y: 0, width: 60, height: 20), mod: "mod-b")
        ])
    }

    // MARK: - Private
    // The events sent so far handled and `view` laid out again.
    private static func settle(_ view: NSView?) {
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        view?.layoutSubtreeIfNeeded()
    }

    private static func window(_ view: NSView) -> NSWindow {
        let window = NSWindow(
            contentRect: CGRect(x: -20000, y: -20000, width: 200, height: 100),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        return window
    }
}
