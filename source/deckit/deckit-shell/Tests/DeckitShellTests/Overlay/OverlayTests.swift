//
//  OverlayTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Foundation
import Testing
import Deck
import DeckitWire
import DeckitSystem
@testable import DeckitShell

// The overlay a page opens beside itself, as main answers and lays it, with no window: the page asks through the
// passage as its script would, and the surface it opens is a page the test makes.
@Suite("Overlay")
@MainActor
struct OverlayTests {
    // MARK: - Property
    final class Surface: OverlaySurface {
        let view = NSView()
        var inputRegion: [CGRect]?
        var isClosed = false

        func close() {
            isClosed = true
        }
    }

    private let identity = Identity()
    private let passage: Passage
    private let page = ModPage()
    private let surface = Surface()
    private let content = Surface() // the document of the page's that takes its keyboard back
    private let overlay: Overlay

    // MARK: - Initializer
    init() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "overlay-tests-\(UUID().uuidString)")
        passage = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        page.listener = passage
        identity.add(page, mod: PageMod(id: "a", granted: []))
        let surface = surface
        overlay = Overlay { _, name, onOpen in
            if name == "deckit-overlay" { onOpen(surface) }
            return true
        }
        let content = content
        overlay.keyboardOf = { _ in content }
        try overlay.bind(passage.layerChannels)
    }

    // MARK: - Test
    @Test("a page asking for its overlay is answered the name it opens it by, at once")
    func open() async {
        // Given
        // When
        let answer = await page.ask(Channels.ShellOverlay.open.name, sync: true)

        // Then
        #expect(
            answer == .object(["value": .object(["name": .string("deckit-overlay")])]),
            "a page asking for its overlay is answered the name it opens it by, at once"
        )
    }

    @Test("an overlay that shows nothing is not laid, and its page hears where it would be")
    func showsNothing() async {
        // Given
        _ = await page.ask(Channels.ShellOverlay.open.name, sync: true)

        // When
        let laid = overlay.withOverlays([.page(page, rect: Self.rect(10, 20, 300, 200))])

        // Then
        #expect(laid.count == 1, "an overlay that shows nothing is not laid")
        #expect(
            page.told.last == Self.frame(0, 0, 300, 200),
            "its page hears where it would be, from its own top left"
        )
    }

    @Test("an overlay that shows is laid over its page at its rect and clip, taking the pointer where it draws")
    func shows() async {
        // Given
        _ = await page.ask(Channels.ShellOverlay.open.name, sync: true)
        let clip = StageModel.Clip(rect: Self.rect(10, 20, 100, 100))

        // When
        await state(shows: true, regions: [Self.object(1, 2, 3, 4)])
        let laid = overlay.withOverlays([.page(page, rect: Self.rect(10, 20, 300, 200), clip: clip)])

        // Then
        guard laid.count == 2, case let .page(over, rect, cut, input, _, _) = laid[1] else {
            Issue.record("an overlay that shows is laid over its page")
            return
        }
        #expect(
            over === surface && rect == Self.rect(10, 20, 300, 200) && cut == clip && input == [Self.rect(1, 2, 3, 4)],
            "an overlay that shows is laid over its page at its rect and clip, taking the pointer where it draws"
        )
    }

    @Test("what an overlay draws as glass lays a material under it, cut to the overlay, at the opacity told")
    func glass() async {
        // Given
        _ = await page.ask(Channels.ShellOverlay.open.name, sync: true)
        var told = Self.object(-5, 10, 50, 20)
        if case var .object(members) = told {
            members["material"] = .string("hud")
            members["cornerRadius"] = .number(8)
            members["opacity"] = .number(0.5)
            told = .object(members)
        }

        // When
        await state(shows: true, materials: [told, .object(["material": .string("none")])])
        let laid = overlay.withOverlays([.page(page, rect: Self.rect(10, 20, 300, 200))])

        // Then
        guard laid.count == 3, case let .material(material, rect, radius, opacity) = laid[1] else {
            Issue.record("what an overlay draws as glass lays a material under it")
            return
        }
        #expect(
            material == .hud && rect == Self.rect(10, 30, 45, 20) && radius == 8 && opacity == 0.5,
            "what an overlay draws as glass lays a material under it, cut to the overlay, at the opacity told"
        )
    }

    @Test("the overlay's surface is its page's, and any other page is its own")
    func ownerOf() async {
        // Given
        _ = await page.ask(Channels.ShellOverlay.open.name, sync: true)

        // When
        let owner = overlay.ownerOf(surface)
        let other = overlay.ownerOf(page)

        // Then
        #expect(owner === page && other === page, "the overlay's surface is its page's, and any other page is its own")
    }

    @Test("an overlay goes with its page: its surface is closed")
    func closed() async {
        // Given
        _ = await page.ask(Channels.ShellOverlay.open.name, sync: true)
        await state(shows: true)

        // When
        passage.page(page, ended: .destroyed)
        let laid = overlay.withOverlays([.page(page, rect: Self.rect(0, 0, 10, 10))])

        // Then
        #expect(surface.isClosed && laid.count == 1, "an overlay goes with its page: its surface is closed")
    }

    @Test("a page loaded again shows nothing over it until its new document tells what its overlay holds")
    func replaced() async {
        // Given
        _ = await page.ask(Channels.ShellOverlay.open.name, sync: true)
        await state(shows: true)

        // When
        passage.page(page, ended: .replaced)
        let laid = overlay.withOverlays([.page(page, rect: Self.rect(0, 0, 10, 10))])

        // Then
        #expect(
            !surface.isClosed && laid.count == 1,
            "a page loaded again shows nothing over it until its new document tells what its overlay holds"
        )
    }

    @Test("a page laid with a spread has its overlay there, uncut, its materials cut to it, and hears where")
    func spread() async {
        // Given
        _ = await page.ask(Channels.ShellOverlay.open.name, sync: true)
        let rect = Self.rect(100, 50, 400, 300)
        let full = Self.rect(0, 0, 1200, 800)
        var told = Self.object(380, -5, 50, 10)
        if case var .object(members) = told {
            members["material"] = .string("popover")
            told = .object(members)
        }
        await state(shows: true, materials: [told])

        // When
        let laid = overlay.withOverlays(
            [.page(page, rect: rect, clip: StageModel.Clip(rect: rect))],
            spreads: [ObjectIdentifier(page): full]
        )

        // Then
        guard laid.count == 3, case let .material(_, glass, _, _) = laid[1],
            case let .page(over, at, cut, _, _, _) = laid[2]
        else {
            Issue.record("a page laid with a spread has its overlay over it")
            return
        }
        #expect(
            over === surface && at == full && cut == nil,
            "a page laid with a spread has its overlay there, uncut"
        )
        #expect(glass == Self.rect(380, 0, 50, 5), "its materials cut to it")
        #expect(page.told.last == Self.frame(-100, -50, 1200, 800), "it hears where, from its own top left")
    }

    @Test("an overlay's materials are none outside it and at an opacity of at most 1, and none where it tells none")
    func materials() async {
        // Given
        _ = await page.ask(Channels.ShellOverlay.open.name, sync: true)
        let told = { (x: Double, opacity: Double) -> JSONValue in
            .object([
                "material": .string("menu"), "x": .number(x), "y": .number(0), "width": .number(10),
                "height": .number(10), "opacity": .number(opacity)
            ])
        }
        await state(shows: true, materials: [told(0, 7), told(500, 1)])
        let rect = Self.rect(0, 0, 400, 300)

        // When
        let laid = overlay.withOverlays([.page(page, rect: rect)])
        await state(shows: true)
        let plain = overlay.withOverlays([.page(page, rect: rect)])

        // Then
        guard laid.count == 3, case let .material(_, _, _, opacity) = laid[1] else {
            Issue.record("an overlay's materials are none outside it")
            return
        }
        #expect(opacity == 1, "an overlay's material is at an opacity of at most 1")
        #expect(plain.count == 2, "an overlay that tells no material has none under it")
    }

    @Test("an overlay asked to take the keyboard takes the one its page has, or its content's, none where neither has")
    func take() async {
        // Given
        _ = await page.ask(Channels.ShellOverlay.open.name, sync: true)
        await state(shows: true)
        let window = windowed()

        // When
        let none = await taken(window, from: nil)
        let fromPage = await taken(window, from: page.view)
        let fromContent = await taken(window, from: content.view)

        // Then
        #expect(!none, "an overlay asked to take the keyboard takes none where neither has it")
        #expect(
            fromPage && fromContent,
            "an overlay asked to take the keyboard takes the one its page has, or its content's"
        )
    }

    @Test("an overlay keeps the keyboard while an element in it holds the focus, then gives it back to the content")
    func giveBack() async {
        // Given
        _ = await page.ask(Channels.ShellOverlay.open.name, sync: true)
        let window = windowed()
        window.makeFirstResponder(surface.view)

        // When
        await state(shows: true, focused: true)
        let kept = window.firstResponder === surface.view
        await state(shows: true)

        // Then
        #expect(kept, "an overlay keeps the keyboard while an element in it holds the focus")
        #expect(window.firstResponder === content.view, "then gives it back to the content of the page's window")
    }

    // MARK: - Private
    private func state(
        shows: Bool,
        focused: Bool = false,
        regions: [JSONValue] = [],
        materials: [JSONValue] = []
    ) async {
        let state = JSONValue.object([
            "shows": .bool(shows), "focused": .bool(focused), "regions": .array(regions), "materials": .array(materials)
        ])
        passage.page(page, told: .object(["channel": .string(Channels.ShellOverlay.state.name), "payload": state]))
        await Task.yield()
    }

    // A window off screen, never shown, holding the page, its overlay and its content.
    private func windowed() -> NSWindow {
        let window = NSWindow(
            contentRect: CGRect(x: -10_000, y: -10_000, width: 400, height: 300),
            styleMask: .borderless,
            backing: .buffered,
            defer: true
        )
        window.isReleasedWhenClosed = false
        for view in [page.view, surface.view, content.view] { window.contentView?.addSubview(view) }

        return window
    }

    // Whether the overlay has the keyboard once asked to take it, `from` holding it before, or none.
    private func taken(_ window: NSWindow, from: NSView?) async -> Bool {
        window.makeFirstResponder(from)
        let take = JSONValue.object(["channel": .string(Channels.ShellOverlay.take.name), "payload": .object([:])])
        passage.page(page, told: take)
        await Task.yield()

        return window.firstResponder === surface.view
    }

    private static func rect(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Rect {
        Rect(x: x, y: y, width: width, height: height)
    }

    private static func object(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> JSONValue {
        .object(["x": .number(x), "y": .number(y), "width": .number(width), "height": .number(height)])
    }

    private static func frame(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> JSONValue {
        .object(["channel": .string(Channels.ShellOverlay.frame.name), "payload": object(x, y, width, height)])
    }
}
