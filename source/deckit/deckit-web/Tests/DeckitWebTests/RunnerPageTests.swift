//
//  RunnerPageTests.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/3/26.
//

import AppKit
import Foundation
import Testing
import Deck
import Deckit
import DeckitWire
import DeckitSystem
@testable import DeckitWeb

// A script mod of a conformance case launched through the core and the runner on its page, booted with page.js
// (deckit build writes it into .build/), in a window off screen that is never shown, in an app never activated: its
// run goes through its transitions, its sync and async asks are answered through the passage, and it ends.
@MainActor
@Suite(.serialized)
struct RunnerPageTests {
    // MARK: - Property
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private static let mods = root.appendingPathComponent("spec/DECKIT-6/conformance/start-is-handed-the-handle/mods")

    // MARK: - Test
    @Test("a mod's run on its page launches, asks, and ends", .timeLimit(.minutes(1)))
    func aModRunsOnItsPage() async throws {
        let key = UUID().uuidString
        try await run(key: key)
        // Its page closed and let go, its store is removed, once WebKit has let go of it too, a moment after.
        let store = ModPage.store(key: key, name: "deckit:test:deckit://mod-b.mod")
        for attempt in 1... {
            do {
                try await ModPage.remove(store: store)
                break
            } catch where attempt < 40 {
                try await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    // MARK: - Private
    // mod-b launched and unloaded; the runner, its page and its window are let go as this returns.
    private func run(key: String) async throws {
        // Given
        let home = FileManager.default.temporaryDirectory.appending(path: "runner-page-tests-\(UUID().uuidString)")
        let core = Core()
        let result = try await core.initialize(
            home: home.appending(path: "home", directoryHint: .isDirectory),
            ship: [],
            sources: [Self.mods],
            api: try #require(Version("1.0.0")),
            permissions: [],
            fields: []
        )
        _ = try await core.readCatalog()
        let log = Log(folder: home.appending(path: "logs"), name: "test")
        let identity = Identity()
        let passage = Passage(identity: identity, log: log)
        let setup = Setup(passage: passage, identity: identity)
        let script = try String(contentsOf: Self.root.appendingPathComponent(".build/page.js"), encoding: .utf8)
        let maker = Maker(key: key, script: script)
        let sut = Runner(
            core: core,
            passage: passage,
            identity: identity,
            maker: maker,
            timeout: result.timeout,
            log: log
        )
        var told: [String] = []
        sut.observe { notification, run in told.append("\(notification) \(run.mod) \(run.number) \(run.state)") }
        var begun: [JSONName: JSONValue] = [:]
        passage.declare([Channels.DeckitConnection.begin, Channels.DeckitOpen.open])
        passage.answer(Channels.DeckitConnection.begin) { payload, _ in
            begun = payload
            return .array([])
        }
        var opened: [String] = []
        passage.answer(Channels.DeckitOpen.open) { payload, _ in
            if case let .string(url)? = payload["url"] { opened.append(url) }
            return .null
        }

        // When
        try await sut.launch("mod-b")
        let running = sut.runOf("mod-b")?.state
        try await until { !opened.isEmpty }
        try await sut.unload(["mod-b"])

        // Then
        #expect(running == .running)
        #expect(begun["run"] == .number(1))
        #expect(opened == ["https://example.com/started"])
        #expect(told == [
            "willLaunch mod-b 1 launching",
            "didLaunch mod-b 1 running",
            "willTerminate mod-b 1 terminating",
            "didTerminate mod-b 1 notRunning"
        ])
        #expect(sut.runOf("mod-b")?.failed == false)
        _ = setup
        maker.close()
    }

    private func until(_ done: () -> Bool) async throws {
        while !done() { try await Task.sleep(for: .milliseconds(20)) }
    }
}

// Makes each mod's page with page.js, in a window off screen that is never shown.
@MainActor
final class Maker: PageMaker {
    private let key: String
    private let script: String
    private let window: NSWindow
    private var pages: [ModPage] = []

    init(key: String, script: String) {
        self.key = key
        self.script = script
        NSApplication.shared.setActivationPolicy(.prohibited)
        window = NSWindow(
            contentRect: NSRect(x: -10000, y: -10000, width: 400, height: 300),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
    }

    func page(for mod: Mod) -> any Page {
        let id = mod.manifest.id
        let page = ModPage(
            mod: id,
            folder: mod.folder,
            store: ModPage.store(key: key, name: "deckit:test:deckit://\(id).mod"),
            script: script
        )
        window.contentView?.addSubview(page.view)
        pages.append(page)

        return page
    }

    func close() {
        for page in pages { page.close() }
        pages = []
    }
}
