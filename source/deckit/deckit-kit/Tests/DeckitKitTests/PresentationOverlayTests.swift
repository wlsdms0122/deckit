//
//  PresentationOverlayTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import AppKit
import SwiftUI
import Testing
import Deck
@testable import DeckitKit

// A window's presentations drawn in its overlay: the content places them, the overlay draws and reads them.
@Suite("PresentationOverlay")
@MainActor
struct PresentationOverlayTests {
    // MARK: - Public
    @Test("a menu the content opens is placed in the overlay, drawn there less where the overlay is laid")
    func menuDrawnInOverlay() throws {
        let overlay = PresentationOverlay()
        var regions: [CGRect] = []
        overlay.onDrawn = { regions = $0 }
        let menu = MenuList(name: "Menu", items: [MenuItem("Alpha") {}, MenuItem("Beta") {}]) { _ in }
        let root = Color.white
            .frame(width: 80, height: 20)
            .anchorPreference(key: Presentations.self, value: .bounds) { anchor in
                [Presentation(id: UUID(), anchor: anchor, content: AnyView(menu), close: {})]
            }
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .modifier(PresentationLayer(open: OpenPresentations(), overlay: overlay))
        let content = HostedSurface(root)
        defer { content.window.close() }
        Self.settle(content.hosting)

        let placed = try #require(overlay.placed.first)
        #expect(overlay.placed.count == 1)
        #expect(placed.bounds == CGRect(x: 10, y: 10, width: 80, height: 20))
        let lines = Self.items(Self.member(content.reading.answer("outline({})"), "lines")) ?? []
        #expect(!lines.contains { Self.member($0, "role") == .string("menu") })

        overlay.lay(at: CGPoint(x: 4, y: 6))
        let drawn = HostedSurface(OverlayContent(overlay: overlay))
        defer { drawn.window.close() }
        Self.settle(drawn.hosting)

        let outline = try #require(drawn.reading.answer("outline({})"))
        let read = try #require(Self.items(Self.member(outline, "lines")))
        #expect(read.map { Self.member($0, "role") } == ["menu", "menuitem", "menuitem"].map { .string($0) })
        let region = try #require(regions.first)
        #expect(abs(region.minX - (10 - 4)) < 0.5)
        #expect(abs(region.minY - (10 + 20 + 4 - 6)) < 0.5)
    }

    @Test("a content with nothing open places nothing")
    func nothingPlaced() {
        let overlay = PresentationOverlay()
        var told: [[PlacedPresentation]] = []
        overlay.onPlaced = { told.append($0) }
        let root = Color.white.modifier(PresentationLayer(open: OpenPresentations(), overlay: overlay))
        let content = HostedSurface(root)
        defer { content.window.close() }
        Self.settle(content.hosting)

        #expect(overlay.placed.isEmpty)
        #expect(told.allSatisfy { $0.isEmpty })
    }

    // MARK: - Private
    private static func settle(_ view: NSView) {
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        view.layoutSubtreeIfNeeded()
    }

    private static func member(_ value: JSONValue?, _ name: JSONName) -> JSONValue? {
        guard case let .object(members)? = value else { return nil }
        return members[name]
    }

    private static func items(_ value: JSONValue?) -> [JSONValue]? {
        guard case let .array(items)? = value else { return nil }
        return items
    }
}
