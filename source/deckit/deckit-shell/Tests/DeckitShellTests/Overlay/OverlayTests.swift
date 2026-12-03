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
            answer == .object(["value": .string("deckit-overlay")]),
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

    // MARK: - Private
    private func state(shows: Bool, regions: [JSONValue] = [], materials: [JSONValue] = []) async {
        let state = JSONValue.object([
            "shows": .bool(shows), "focused": .bool(false), "regions": .array(regions), "materials": .array(materials)
        ])
        passage.page(page, told: .object(["channel": .string(Channels.ShellOverlay.state.name), "payload": state]))
        await Task.yield()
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
