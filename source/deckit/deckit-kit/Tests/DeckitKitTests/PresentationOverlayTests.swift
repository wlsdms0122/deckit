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
        #expect(abs(region.minX - MenuPlacement.margin) < 0.5)
        #expect(abs(region.minY - (10 + 20 + 4 - 6)) < 0.5)
    }

    @Test("a press on a page puts away every presentation shown, the last first, and none where none is")
    func pageCloses() {
        let open = OpenPresentations()
        var closed: [String] = []
        for name in ["menu", "popover"] {
            let close = { closed.append(name) }
            open.show(PlacedPresentation(id: UUID(), bounds: .zero, content: AnyView(EmptyView()), close: close))
        }

        let first = open.closeAll()
        let again = open.closeAll()

        #expect(first && !again)
        #expect(closed == ["popover", "menu"])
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

    @Test("a context menu opens at the point it is given, or where the secondary press fell without one")
    func contextMenuOpening() throws {
        let given = try #require(Self.contextOpened(at: CGPoint(x: 5, y: 24)))
        let fell = try #require(Self.contextOpened(at: nil))

        #expect(given.origin == CGPoint(x: 10 + 5, y: 10 + 24))
        #expect(fell.origin == CGPoint(x: 10 + 50, y: 10 + 15))
    }

    @Test("a menu opens under the bounds of the view it is on, gap under them, and over them where it does not fit")
    func menuUnderRect() throws {
        let overlay = PresentationOverlay()
        let root = Color.white
            .frame(width: 80, height: 20)
            .deckitMenu(isPresented: .constant(true), items: [MenuItem("Alpha") {}])
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .modifier(PresentationLayer(open: OpenPresentations(), overlay: overlay))
        let content = HostedSurface(root)
        defer { content.window.close() }
        Self.settle(content.hosting)
        let placed = try #require(overlay.placed.first)
        #expect(placed.bounds == CGRect(x: 10, y: 10, width: 80, height: 20))
        #expect(placed.gap == 4)

        let room = CGSize(width: 400, height: 600)
        let size = CGSize(width: 120, height: 100)
        let under = MenuPlacement.origin(
            box: CGRect(x: 40, y: 100, width: 80, height: 20),
            gap: 4,
            size: size,
            room: room
        )
        let over = MenuPlacement.origin(
            box: CGRect(x: 40, y: 540, width: 80, height: 20),
            gap: 4,
            size: size,
            room: room
        )
        let kept = MenuPlacement.origin(
            box: CGRect(x: 360, y: 100, width: 30, height: 20),
            gap: 4,
            size: size,
            room: room
        )
        #expect(under == CGPoint(x: 40, y: 124))
        #expect(over == CGPoint(x: 40, y: 540 - 4 - 100))
        #expect(kept == CGPoint(x: 400 - 120 - MenuPlacement.margin, y: 124))
    }

    // MARK: - Private
    private static func settle(_ view: NSView) {
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        view.layoutSubtreeIfNeeded()
    }

    // Where the menu of a view 80 by 20 at 10, 10 opens, `point` given to it, as a secondary press falls at 50, 15
    // in the view.
    private static func contextOpened(at point: CGPoint?) -> CGRect? {
        let overlay = PresentationOverlay()
        let root = Color.white
            .frame(width: 80, height: 20)
            .deckitContextMenu(at: point) { [MenuItem("Alpha") {}] }
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .modifier(PresentationLayer(open: OpenPresentations(), overlay: overlay))
        let content = HostedSurface(root)
        defer { content.window.close() }
        settle(content.hosting)
        guard let click = clickView(in: content.hosting) else { return nil }
        let location = click.convert(CGPoint(x: 50, y: 15), to: nil)
        guard let event = NSEvent.mouseEvent(
            with: .rightMouseDown,
            location: location,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: content.window.windowNumber,
            context: nil,
            eventNumber: 0,
            clickCount: 1,
            pressure: 1
        ) else { return nil }
        click.rightMouseDown(with: event)
        settle(content.hosting)
        return overlay.placed.first?.bounds
    }

    private static func clickView(in view: NSView) -> SecondaryClickView? {
        if let click = view as? SecondaryClickView { return click }
        return view.subviews.lazy.compactMap { clickView(in: $0) }.first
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
