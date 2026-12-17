//
//  PanelOverlayTests.swift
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

// The overlay of a panel window's content the shell made, laid by the desktop over the whole stage, so what it draws
// past the panel's rect is drawn and takes the pointer there.
@Suite("Panel overlay")
@MainActor
struct PanelOverlayTests {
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
    private let content = Surface()
    private let surface = Surface()
    private let overlay: Overlay
    private let stage = RecordingStage()
    private let desktop: Desktop

    // MARK: - Initializer
    init() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "panel-overlay-tests-\(UUID().uuidString)")
        passage = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        page.listener = passage
        identity.add(page, mod: PageMod(id: "bar", granted: []))
        overlay = Overlay { _, _, _ in false }
        let content = content
        let surface = surface
        overlay.contentOf = { _, id in ContentOverlay(content: content, id: id + 100) { surface } }
        try overlay.bind(passage.layerChannels)
        desktop = Desktop(
            stage: stage,
            machine: RecordingMachine(),
            overlay: overlay,
            state: KeptState(folder: "shell")
        )
    }

    // MARK: - Test
    @Test("a panel's content has its overlay over the whole stage, uncut")
    func spread() async {
        // Given
        await shown()

        // When
        desktop.update()

        // Then
        let full = Rect(x: 0, y: 0, size: stage.size)
        let laid = desktop.layers(of: Desktop.local).first { layer in
            guard case let .page(laid, _, _, _, _, _) = layer else { return false }
            return laid === surface
        }
        guard case let .page(_, rect, clip, _, _, _) = laid else {
            Issue.record("a panel's content has its overlay laid")
            return
        }
        #expect(rect == full && clip == nil, "a panel's content has its overlay over the whole stage, uncut")
    }

    @Test("a panel's content has its overlay read over the whole stage, where it is laid")
    func read() async {
        // Given
        await shown()

        // When
        desktop.update()

        // Then
        let full = Rect(x: 0, y: 0, size: stage.size)
        let read = desktop.pagesRead(1).first { fact in fact.page === surface }
        #expect(read?.rect == full, "a panel's content has its overlay read over the whole stage, where it is laid")
    }

    @Test("a content laid unseen has its overlay laid unseen at its spread, taking no pointer")
    func unseen() async {
        // Given
        await shown()
        let full = Rect(x: 0, y: 0, size: stage.size)
        let unseen = Stage.Layer.page(
            content,
            rect: Rect(x: 40, y: 0, width: 200, height: 28),
            input: [],
            opacity: 0
        )

        // When
        let layers = overlay.withOverlays([unseen], spreads: [ObjectIdentifier(content): full])

        // Then
        let laid = layers.first { layer in
            guard case let .page(laid, _, _, _, _, _) = layer else { return false }
            return laid === surface
        }
        guard case let .page(_, rect, clip, input, opacity, _) = laid else {
            Issue.record("a content laid unseen has its overlay laid")
            return
        }
        #expect(
            rect == full && clip == nil && input == [] && opacity == 0,
            "a content laid unseen has its overlay laid unseen at its spread, taking no pointer"
        )
    }

    // MARK: - Private
    // The panel `w1`, 200 by 28, with its content, whose overlay shows.
    private func shown() async {
        desktop.openPanel(1, mod: "bar", name: "w1", size: Size(width: 200, height: 28))
        desktop.setContent(1, content)
        _ = await page.ask(Channels.ShellOverlay.open.name, .object(["id": .number(1)]), sync: true)
        let state = JSONValue.object([
            "id": .number(1), "shows": .bool(true), "focused": .bool(false), "regions": .array([]),
            "materials": .array([])
        ])
        passage.page(page, told: .object(["channel": .string(Channels.ShellOverlay.state.name), "payload": state]))
        await Task.yield()
    }
}
