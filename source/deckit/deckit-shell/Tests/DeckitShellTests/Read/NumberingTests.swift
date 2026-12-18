//
//  NumberingTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/5/26.
//

import AppKit
import Foundation
import Testing
import Deck
import DeckitWire
import DeckitSystem
import DeckitWeb
@testable import DeckitShell

// How the documents a seat reads are numbered: in the order a reading first lists them, whichever page was heard or
// answered first.
@Suite("Numbering")
@MainActor
struct NumberingTests {
    // A window's content or an overlay whose reader answers its outline of one line, after `delay`.
    private final class Content: OverlaySurface, ReadPage {
        let view = NSView()
        var inputRegion: [CGRect]?
        var isClosed = false
        let delay: Duration

        init(delay: Duration = .zero) {
            self.delay = delay
        }

        func close() {
            isClosed = true
        }

        func reader(_ call: String) async -> JSONValue? {
            try? await Task.sleep(for: delay)
            let line: JSONValue = .object([
                "depth": .number(0),
                "role": .string("textbox"),
                "name": .string("Line"),
                "states": .array([]),
                "number": .number(2)
            ])
            return .object([
                "key": .string("k"),
                "count": .number(1),
                "width": .number(200),
                "height": .number(172),
                "lines": .array([line]),
                "line": line,
                "rect": .object(["x": .number(4), "y": .number(2), "width": .number(20), "height": .number(10)])
            ])
        }
    }

    // MARK: - Test
    @Test(
        "a document is numbered as a reading first lists it, whichever page was heard or answered first, and keeps it",
        arguments: [true, false]
    )
    func listed(_ first: Bool) async throws {
        // Given
        let desktop = Desktop(
            stage: RecordingStage(),
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell")
        )
        let pages = PageRead()
        let read = Read(desktop: desktop, pages: pages, shown: { _ in false }) { [:] }
        let contents = [Content(delay: .milliseconds(20)), Content()]
        for (at, content) in contents.enumerated() {
            open(desktop, at + 1)
            desktop.setContent(at + 1, content)
        }
        for content in first ? contents : contents.reversed() { pages.told(content, key: "k", count: 1) }
        // When
        async let two = documentsOf(read, "w2")
        async let one = documentsOf(read, "w1")
        let both = try await [two, one]
        let again = try await documentsOf(read, "w2")
        // Then
        #expect(both == ["1 1.2", "2 2.2"])
        #expect(again == "1 1.2")
    }

    @Test("an element of a panel window's page is read where the panel window lies")
    func panel() async throws {
        // Given
        let desktop = Desktop(
            stage: RecordingStage(),
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell")
        )
        let pages = PageRead()
        let read = Read(desktop: desktop, pages: pages, shown: { page in desktop.shows(page) }) { [:] }
        desktop.openPanel(1, mod: "mod-a", name: "p", size: Size(width: 120, height: 32))
        desktop.setContent(1, Content())
        let frame = try #require(desktop.panelsNow().first?.frame)
        // When
        let documents = try await documentsOf(read, "w1")
        let query: [JSONName: JSONValue] = ["of": .string("node"), "ref": .string("1.2"), "format": .string("json")]
        let answer = try await read.answer(Desktop.local, query)
        // Then
        #expect(documents == "1 1.2")
        #expect(answer["data"]?["rect"] == .object([
            "x": .number(frame.x + 4), "y": .number(frame.y + 2), "width": .number(20), "height": .number(10)
        ]))
    }

    @Test("the overlay of a mod's page is listed after the content of the window the page is laid at")
    func overlay() async throws {
        // Given
        let folder = FileManager.default.temporaryDirectory.appending(path: "numbering-tests-\(UUID().uuidString)")
        let identity = Identity()
        let passage = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        let page = ModPage()
        page.listener = passage
        identity.add(page, mod: PageMod(id: "mod-a", granted: []))
        let surface = Content()
        let overlay = Overlay { _, name, onOpen in
            if name == "deckit-overlay" { onOpen(surface) }
            return true
        }
        try overlay.bind(passage.layerChannels)
        let desktop = Desktop(
            stage: RecordingStage(),
            machine: RecordingMachine(),
            overlay: overlay,
            state: KeptState(folder: "shell")
        )
        let read = Read(desktop: desktop, pages: PageRead(), shown: { page in desktop.shows(page) }) { [:] }
        open(desktop, 1, page: page)
        desktop.setContent(1, Content())
        _ = await page.ask(Channels.ShellOverlay.open.name, sync: true)
        let state = JSONValue.object([
            "shows": .bool(true), "focused": .bool(false), "regions": .array([]), "materials": .array([])
        ])
        passage.page(page, told: .object(["channel": .string(Channels.ShellOverlay.state.name), "payload": state]))
        await Task.yield()
        // When
        let documents = try await documentsOf(read, "w1")
        // Then
        #expect(documents == "1 1.2,2 2.2")
    }

    @Test("the overlay of a window's content is listed after the content, at the content's rect")
    func contentOverlay() async throws {
        // Given
        let folder = FileManager.default.temporaryDirectory.appending(path: "numbering-tests-\(UUID().uuidString)")
        let identity = Identity()
        let passage = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        let page = ModPage()
        page.listener = passage
        identity.add(page, mod: PageMod(id: "mod-a", granted: []))
        let content = Content()
        let surface = Content()
        let overlay = Overlay { _, _, _ in false }
        overlay.contentOf = { _, id in
            id == 1 ? ContentOverlay(content: content, id: 9) { surface } : nil
        }
        try overlay.bind(passage.layerChannels)
        let desktop = Desktop(
            stage: RecordingStage(),
            machine: RecordingMachine(),
            overlay: overlay,
            state: KeptState(folder: "shell")
        )
        let read = Read(desktop: desktop, pages: PageRead(), shown: { page in desktop.shows(page) }) { [:] }
        open(desktop, 1)
        desktop.setContent(1, content)
        _ = await page.ask(Channels.ShellOverlay.open.name, .object(["id": .number(1)]), sync: true)
        let state = JSONValue.object([
            "shows": .bool(true), "focused": .bool(false), "regions": .array([]), "materials": .array([]),
            "id": .number(1)
        ])
        passage.page(page, told: .object(["channel": .string(Channels.ShellOverlay.state.name), "payload": state]))
        await Task.yield()
        // When
        let pages = desktop.pagesRead(1)
        let documents = try await documentsOf(read, "w1")
        // Then
        #expect(pages.map(\.part) == ["content", "overlay"])
        #expect(pages.last?.page === surface && pages.last?.rect == pages.first?.rect, "the overlay at the content")
        #expect(documents == "1 1.2,2 2.2")
    }

    @Test("a floating window shows its content, then the overlay over it, each at its frame in the desktop's points")
    func floating() async throws {
        // Given
        let folder = FileManager.default.temporaryDirectory.appending(path: "numbering-tests-\(UUID().uuidString)")
        let identity = Identity()
        let passage = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        let page = ModPage()
        page.listener = passage
        identity.add(page, mod: PageMod(id: "mod-a", granted: []))
        let surface = Content()
        let overlay = Overlay { _, name, onOpen in
            if name == "deckit-overlay" { onOpen(surface) }
            return true
        }
        try overlay.bind(passage.layerChannels)
        let desktop = Desktop(
            stage: RecordingStage(),
            machine: RecordingMachine(),
            overlay: overlay,
            state: KeptState(folder: "shell")
        )
        desktop.openFloating(2, mod: "mod-a", name: "f", size: Size(width: 200, height: 100), activates: false)
        desktop.setContent(2, page)
        _ = await page.ask(Channels.ShellOverlay.open.name, sync: true)
        let state = JSONValue.object([
            "shows": .bool(true), "focused": .bool(false), "regions": .array([]), "materials": .array([])
        ])
        passage.page(page, told: .object(["channel": .string(Channels.ShellOverlay.state.name), "payload": state]))
        await Task.yield()
        // When
        let read = desktop.pagesRead(2)
        // Then
        let frame = try #require(desktop.floatingRead().first).frame
        #expect(read.map(\.part) == ["content", "overlay"])
        #expect(read.first?.page === page && read.last?.page === surface, "its content, then the overlay over it")
        #expect(read.allSatisfy { $0.rect == frame }, "each at its frame")
        #expect(desktop.pageRead(page)?.window == 2, "its page found in it, as a node of it is read")
        #expect(desktop.shows(page) && desktop.shows(surface), "its pages shown, so what a seat read of them is kept")
    }

    @Test("a floating window holds its mod's page where the mod has no other window: the page's overlay is read")
    func floatingHolds() async throws {
        // Given
        let (desktop, surface) = try await floatingOverPage(normal: false)
        // When
        let read = desktop.pagesRead(2)
        // Then
        #expect(read.map(\.part) == ["content", "overlay"])
        #expect(read.last?.page === surface, "the overlay of its mod's page")
    }

    @Test("a floating window does not hold its mod's page while the mod has a normal window")
    func floatingYields() async throws {
        // Given
        let (desktop, _) = try await floatingOverPage(normal: true)
        // When
        let read = desktop.pagesRead(2)
        // Then
        #expect(read.map(\.part) == ["content"])
    }

    // MARK: - Private
    // A desktop with floating window 2 of mod-a, its content a page of its own, over mod-a's page, which draws an
    // overlay (the surface), and with mod-a's normal window 1 too where `normal`.
    private func floatingOverPage(normal: Bool) async throws -> (Desktop, Content) {
        let folder = FileManager.default.temporaryDirectory.appending(path: "numbering-tests-\(UUID().uuidString)")
        let identity = Identity()
        let passage = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        let page = ModPage()
        page.listener = passage
        identity.add(page, mod: PageMod(id: "mod-a", granted: []))
        let surface = Content()
        let overlay = Overlay { _, name, onOpen in
            if name == "deckit-overlay" { onOpen(surface) }
            return true
        }
        try overlay.bind(passage.layerChannels)
        let desktop = Desktop(
            stage: RecordingStage(),
            machine: RecordingMachine(),
            overlay: overlay,
            state: KeptState(folder: "shell")
        )
        if normal {
            desktop.open(
                1,
                mod: "mod-a",
                name: "main",
                page: page,
                size: Size(width: 300, height: 200),
                minimum: Size(width: 0, height: 0),
                bar: Layout.Bar(),
                title: "",
                activates: false
            )
        }
        desktop.openFloating(
            2,
            mod: "mod-a",
            name: "f",
            page: page,
            size: Size(width: 200, height: 100),
            activates: false
        )
        desktop.setContent(2, Content())
        _ = await page.ask(Channels.ShellOverlay.open.name, sync: true)
        let state = JSONValue.object([
            "shows": .bool(true), "focused": .bool(false), "regions": .array([]), "materials": .array([])
        ])
        passage.page(page, told: .object(["channel": .string(Channels.ShellOverlay.state.name), "payload": state]))
        await Task.yield()
        return (desktop, surface)
    }

    // Each document `window` reads, as its number and the ref of its first line.
    private func documentsOf(_ read: Read, _ window: String) async throws -> String {
        let query: [JSONName: JSONValue] = [
            "of": .string("window"), "window": .string(window), "format": .string("json")
        ]
        let answer = try await read.answer(Desktop.local, query)
        let documents = answer["data"]?["documents"]?.array ?? []
        return documents.map { document in
            let number = Int(document["document"]?.finite ?? -1)
            return "\(number) \(document["lines"]?.array?.first?["ref"]?.string ?? "")"
        }.joined(separator: ",")
    }

    private func open(_ desktop: Desktop, _ id: Int, page: (any StagePage)? = nil) {
        desktop.open(
            id,
            mod: "mod-a",
            name: "w\(id)",
            page: page,
            size: Size(width: 200, height: 200),
            minimum: Size(width: 0, height: 0),
            bar: Layout.Bar(),
            title: "w\(id)",
            activates: true
        )
    }
}
