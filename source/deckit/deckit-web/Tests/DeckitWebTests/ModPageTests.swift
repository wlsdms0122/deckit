//
//  ModPageTests.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/3/26.
//

import AppKit
import Foundation
import Testing
import Deck
import DeckitSystem
@testable import DeckitWeb

// A script mod of a conformance case run in its page, booted with page.js (deckit build writes it into .build/), in a
// window off screen that is never shown, in an app that is never activated. The test answers as main does: the page's
// setup and load, sync; a lifecycle's begin and the mod's ask to open an address, async; then it asks the page to stop,
// a question told to deckit's world, which the page answers with a tell.
@MainActor
@Suite(.serialized)
struct ModPageTests {
    // MARK: - Property
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private static let mods = root.appendingPathComponent("spec/DECKIT-6/conformance/start-is-handed-the-handle/mods")

    // MARK: - Test
    @Test(.timeLimit(.minutes(1)))
    func aPageBootsRunsItsModAndIsTold() async throws {
        let store = ModPage.store(key: UUID().uuidString, name: "deckit:test:deckit://mod-b.mod")
        try await run(in: store)
        // The page closed and let go, its store is removed, once WebKit has let go of it too, a moment after.
        for attempt in 1... {
            do {
                try await ModPage.remove(store: store)
                break
            } catch where attempt < 40 {
                try await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func aPageAsksItsDialogsOfItsDialogsAndIsRefusedAsItCloses() async throws {
        let dialogs = PageDialogs()
        var asked: [PageDialog] = []
        var waiting: CheckedContinuation<JSONValue?, Never>?
        dialogs.dialogs { _, dialog in
            asked.append(dialog)
            if dialog.kind == "confirm" { return .bool(true) }
            return await withCheckedContinuation { continuation in waiting = continuation }
        }
        let store = ModPage.store(key: UUID().uuidString, name: "deckit:test:dialogs")
        let (page, window, _) = try await started(in: store)
        page.dialogs = dialogs
        var ended = false
        _ = dialogs.watch(page) { ended = true }

        let confirmed = try await page.web.callAsyncJavaScript("return confirm('Sure?')", contentWorld: .page)
        #expect(confirmed as? Bool == true)
        var prompted: Result<Any?, any Error>?
        page.web.callAsyncJavaScript("return prompt('Name?', 'a')", in: nil, in: .page) { result in
            prompted = result.map { $0 }
        }
        try await until { asked.count == 2 }
        #expect(asked.map(\.kind) == ["confirm", "prompt"])
        #expect(asked.map(\.message) == ["Sure?", "Name?"])
        #expect(asked.last?.value == "a")

        page.close()
        #expect(ended)
        waiting?.resume(returning: .string("late"))
        try await until { prompted != nil }
        #expect((try? prompted?.get()) as? String == nil)
        withExtendedLifetime(window) {}
    }

    @Test(.timeLimit(.minutes(1)))
    func aPressItPreventsAsksAnAlertInPlaceOfAMenu() async throws {
        let dialogs = PageDialogs()
        var asked: [PageDialog] = []
        dialogs.dialogs { _, dialog in
            asked.append(dialog)
            return nil
        }
        let store = ModPage.store(key: UUID().uuidString, name: "deckit:test:unsupported")
        let (page, window, _) = try await started(in: store)
        page.dialogs = dialogs

        // What Menuless posts in deckit's world as it prevents a press, which a script cannot make as trusted.
        _ = try await page.web.callAsyncJavaScript(
            "webkit.messageHandlers.\(Menuless.handler).postMessage('')",
            contentWorld: Messages.world
        )
        try await until { !asked.isEmpty }
        #expect(asked.map(\.kind) == ["alert"])
        #expect(asked.first?.message == Menuless.unsupported)
        let unheard = try await page.web.callAsyncJavaScript(
            "return window.webkit?.messageHandlers?.\(Menuless.handler) === undefined",
            contentWorld: .page
        )
        #expect(unheard as? Bool == true)
        page.close()
        withExtendedLifetime(window) {}
    }

    @Test(.timeLimit(.minutes(1)))
    func aPageGivenTheReaderIsReadAndHeard() async throws {
        let store = ModPage.store(key: UUID().uuidString, name: "deckit:test:reader")
        let (page, window, _) = try await started(in: store, reader: Self.reader())
        var heard: [(key: String, count: Int)] = []
        page.onReader = { from, key, count in
            if from === page { heard.append((key, count)) }
        }

        page.view.frame = window.contentView?.bounds ?? .zero
        _ = try await page.web.callAsyncJavaScript(
            "document.body.append(Object.assign(document.createElement('button'), { textContent: 'Read' }))",
            contentWorld: .page
        )
        try await until { !heard.isEmpty }

        let outline = await page.reader("outline({})")
        guard case let .object(answer)? = outline, case let .string(key)? = answer["key"],
            case let .array(lines)? = answer["lines"]
        else { throw ReaderUnanswered() }
        #expect(heard.allSatisfy { $0.key == key })
        #expect(!lines.isEmpty)

        page.close()
        #expect(await page.reader("outline({})") == nil)
        withExtendedLifetime(window) {}
    }

    @Test
    func aStoreIsNamedAsDeckitElectronNamesIt() {
        // storeOf('key', 'deckit:id:deckit://mod.mod') of deckit-electron/webkit/model/store.js.
        #expect(
            ModPage.store(key: "key", name: "deckit:id:deckit://mod.mod").uuidString.lowercased()
                == "c8b94213-0d02-510c-9f96-76f3c4b62509"
        )
    }

    // MARK: - Private
    // The page of mod-b in `store`, from its load to its close; the page and its window are let go as it returns.
    private func run(in store: UUID) async throws {
        let (page, window, main) = try await started(in: store)
        let asked = main.asked.map { "\($0.carrier) \($0.channel)" }
        #expect(asked.starts(with: ["sync deckit-shell:page-setup", "sync deckit-shell:mod-load"]))
        #expect(asked.contains("async deckit-shell:connection-begin"))
        #expect(main.opened == ["https://example.com/started"])

        page.tell(.object(["channel": .string("deckit-shell:mod-stop"), "id": .number(1), "payload": .object([:])]))
        try await until { main.told.contains { $0.channel == "deckit-shell:mod-stop" } }
        #expect(main.told.first { $0.channel == "deckit-shell:mod-stop" }?.body["id"] == .number(1))

        await #expect(throws: StoreInUse.self) { try await ModPage.remove(store: store) }
        page.close()
        withExtendedLifetime(window) {}
    }

    // The page of mod-b in `store`, started, its listener `main`, in a window off screen that is never shown.
    private func started(in store: UUID, reader: String? = nil) async throws -> (ModPage, NSWindow, Main) {
        let script = try String(contentsOf: Self.root.appendingPathComponent(".build/page.js"), encoding: .utf8)
        let folder = Self.mods.appendingPathComponent("mod-b")
        let main = Main(source: try String(contentsOf: folder.appendingPathComponent("main.js"), encoding: .utf8))
        NSApplication.shared.setActivationPolicy(.prohibited)
        let window = NSWindow(
            contentRect: NSRect(x: -10000, y: -10000, width: 400, height: 300),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        let page = ModPage(mod: "mod-b", folder: folder, store: store, script: script, reader: reader)
        page.listener = main
        window.contentView?.addSubview(page.view)
        page.load()
        try await until { main.told.contains { $0.channel == "deckit-shell:mod-started" } }

        return (page, window, main)
    }

    private func until(_ done: () -> Bool) async throws {
        while !done() { try await Task.sleep(for: .milliseconds(20)) }
    }

    // The reader as the conformance command writes it: `READER` of deckit-electron/read/reader.js, `install` run.
    private static func reader() throws -> String {
        let file = root.appendingPathComponent("source/deckit/deckit-electron/read/reader.js")
        let source = try String(contentsOf: file, encoding: .utf8)
        guard let export = source.range(of: "export const READER") else { throw ReaderUnanswered() }
        return "(() => {\n\(source[..<export.lowerBound])\ninstall();\n})();\n"
    }
}

private struct ReaderUnanswered: Error {}

// What main answers a page, as deckit-shell's main sides would, for one mod with no layers, granted nothing.
@MainActor
private final class Main: PageListener {
    struct Arrival {
        let carrier: String
        let channel: String
        let body: [JSONName: JSONValue]
    }

    let source: String
    private(set) var told: [Arrival] = []
    private(set) var asked: [Arrival] = []
    private(set) var opened: [String] = []

    init(source: String) {
        self.source = source
    }

    func page(_ page: any Page, told message: JSONValue) {
        told.append(Self.arrival(message, on: "async"))
    }

    func page(_ page: any Page, ended ending: PageEnding) {}

    func page(_ page: any Page, asked message: JSONValue, sync: Bool) async -> JSONValue {
        let arrival = Self.arrival(message, on: sync ? "sync" : "async")
        asked.append(arrival)
        switch arrival.channel {
        case "deckit-shell:page-setup":
            return .object(["value": .object(["layers": .array([])])])

        case "deckit-shell:mod-load":
            let manifest: JSONValue = .object([
                "id": .string("mod-b"), "version": .string("1.0.0"), "api": .string("1.0.0"),
                "main": .string("main.js"), "fields": .object([:])
            ])
            return .object(["value": .object([
                "manifest": manifest, "granted": .array([]), "end": .number(1000), "run": .number(1),
                "source": .string(source)
            ])])

        case "deckit-shell:connection-begin":
            return .object(["value": .array([])])

        case "deckit-shell:open":
            if case let .object(payload)? = arrival.body["payload"], case let .string(url)? = payload["url"] {
                opened.append(url)
            }
            return .object(["value": .null])

        default:
            return .object(["error": .object(["message": .string("no \(arrival.channel)")])])
        }
    }

    private static func arrival(_ body: JSONValue, on carrier: String) -> Arrival {
        guard case let .object(members) = body else { return Arrival(carrier: carrier, channel: "", body: [:]) }
        guard case let .string(channel)? = members["channel"] else {
            return Arrival(carrier: carrier, channel: "", body: members)
        }
        return Arrival(carrier: carrier, channel: channel, body: members)
    }
}
