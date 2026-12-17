//
//  ContentOverlayTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/18/26.
//

import AppKit
import Foundation
import Testing
import Deck
import DeckitWire
import DeckitSystem
@testable import DeckitShell

// The overlay of a window's content a page that lays none of its own asks for, by the window's id: keyed, laid and
// read by that content, as a page's overlay is by the page.
@Suite("Content overlay")
@MainActor
struct ContentOverlayTests {
    // MARK: - Property
    private let identity = Identity()
    private let passage: Passage
    private let page = ModPage()
    private let content = OverlayTests.Surface() // the content of the page's window 3
    private let surface = OverlayTests.Surface() // its overlay
    private let overlay: Overlay

    // MARK: - Initializer
    init() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "content-overlay-\(UUID().uuidString)")
        passage = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        page.listener = passage
        identity.add(page, mod: PageMod(id: "a", granted: []))
        overlay = Overlay { _, _, _ in false }
        let content = content
        let surface = surface
        overlay.contentOf = { _, id in
            id == 3 ? ContentOverlay(content: content, id: 9) { surface } : nil
        }
        try overlay.bind(passage.layerChannels)
    }

    // MARK: - Test
    @Test("a content's overlay that shows anything is laid over the content and read as its, with the window's id")
    func laidOverContent() async {
        // Given
        let answer = await page.ask(Channels.ShellOverlay.open.name, .object(["id": .number(3)]), sync: true)
        let state = JSONValue.object(["shows": .bool(true), "focused": .bool(false), "regions": .array([]),
            "materials": .array([]), "id": .number(3)])
        passage.page(page, told: .object(["channel": .string(Channels.ShellOverlay.state.name), "payload": state]))
        await Task.yield()

        // When
        let laid = overlay.withOverlays([.page(content, rect: Rect(x: 10, y: 20, width: 300, height: 28))])

        // Then
        guard laid.count == 2, case let .page(over, _, _, _, _, _) = laid[1] else {
            Issue.record("a content's overlay that shows anything is laid over it")
            return
        }
        #expect(
            answer["value"] == .object(["name": .string(Overlay.name), "surface": .number(9)]),
            "the page hears the overlay's name and the id of the surface it is drawn in"
        )
        #expect(over === surface, "a content's overlay that shows anything is laid over it")
        #expect(overlay.surfaceOver(content) === surface, "the overlay is read as the content's")
        #expect(overlay.ownerOf(surface) === content, "the overlay is the content's")
        let frame = JSONValue.object([
            "x": .number(0), "y": .number(0), "width": .number(300), "height": .number(28), "id": .number(3)
        ])
        #expect(
            page.told.last == .object(["channel": .string(Channels.ShellOverlay.frame.name), "payload": frame]),
            "the page hears where its content's overlay is laid, with the window's id"
        )
    }

    @Test("a page asking for the overlay of a window that is no content of its own is refused")
    func noContent() async {
        // Given
        // When
        let answer = await page.ask(Channels.ShellOverlay.open.name, .object(["id": .number(4)]), sync: true)

        // Then
        #expect(answer["value"] == nil, "a page asking for the overlay of no content of its own is refused")
        #expect(overlay.surfaceOver(page) == nil, "no overlay is the page's")
    }
}
