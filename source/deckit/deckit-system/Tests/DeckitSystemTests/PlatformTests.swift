//
//  PlatformTests.swift
//  DeckitSystemTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
import Deck
import Deckit
import DeckitWire
@testable import DeckitSystem

// The services over the machine, each on a machine the test stands in: what is copied, notifications, opening outside,
// and what runs the mods. Page `a` runs mod `a`, granted every permission they hold to; `b` runs mod `b`, granted
// none; `c` runs no mod.
@MainActor
@Suite("Platform")
struct PlatformTests {
    // MARK: - Property
    private let folder = FileManager.default.temporaryDirectory.appending(path: "platform-tests-\(UUID().uuidString)")
    private let identity = Identity()
    private let machine = FakeMachine()
    private let log: Log
    private let passage: Passage
    private let a = FakePage()
    private let b = FakePage()
    private let c = FakePage()
    private let services: [AnyObject]

    // MARK: - Initializer
    init() {
        log = Log(folder: folder, name: "test")
        passage = Passage(identity: identity, log: log)
        let granted = [
            "system.clipboard-read", "system.clipboard-write", "system.notifications", "system.file-handlers",
            "deckit.mods"
        ]
        identity.add(a, mod: PageMod(id: "a", granted: granted))
        identity.add(b, mod: PageMod(id: "b", granted: []))
        identity.add(c, name: "c")
        for page in [a, b, c] { page.listener = passage }
        let kept = InitializeResult(
            mods: folder.appending(path: "mods", directoryHint: .isDirectory),
            data: folder.appending(path: "data", directoryHint: .isDirectory),
            timeout: RunTimeout(launch: 20, end: 5),
            seats: .standard
        )
        let about = About(version: "0.1.0", source: "abc", name: "deckit", home: URL(filePath: "/Users/me/"))
        services = [
            Clipboard(passage: passage, machine: machine),
            Notifications(passage: passage, machine: machine, log: log),
            Opening(passage: passage, machine: machine),
            Runtime(passage: passage, about: about, kept: kept, log: log, machine: machine)
        ]
    }

    // MARK: - Test
    @Test("what is copied is read and written for a mod granted it, and refused NOT_PERMITTED for one that is not")
    func clipboard() async {
        // Given
        machine.copied = "before"

        // When
        let read = await a.ask("deckit-shell:clipboard-read")
        let written = await a.ask("deckit-shell:clipboard-write", .object(["text": .string("after")]))
        let refused = [
            await b.ask("deckit-shell:clipboard-read"),
            await b.ask("deckit-shell:clipboard-write", .object(["text": .string("no")]))
        ]

        // Then
        #expect(read == .object(["value": .string("before")]))
        #expect(written == .object(["value": .null]))
        #expect(refused.map(refusal) == ["call NOT_PERMITTED", "call NOT_PERMITTED"])
        #expect(machine.asked == ["read", "write after"])
    }

    @Test("a notification is shown as asked, its press told to the page that asked, and one not shown answered false")
    func notifications() async {
        // Given
        let shown = await a.ask("deckit-shell:notification-show", note("n1", silent: true))
        machine.refuses = true
        let notShown = await a.ask("deckit-shell:notification-show", note("n2", silent: false))
        let refused = await b.ask("deckit-shell:notification-show", note("n3", silent: false))

        // When
        machine.press(0)

        // Then
        #expect(shown == .object(["value": .bool(true)]))
        #expect(notShown == .object(["value": .bool(false)]))
        #expect(refusal(refused) == "call NOT_PERMITTED")
        #expect(machine.asked == ["show Title Body true", "show Title Body false"])
        #expect(a.messages == [.object([
            "channel": .string("deckit-shell:notification-pressed"),
            "payload": .object(["id": .string("n1")])
        ])])
        #expect(b.messages.isEmpty)
    }

    @Test("the web opens in the browser as its URL is written, brought forward unless asked not to")
    func openWeb() async {
        // Given
        // When
        let web = await open(b, "https://example.com")
        _ = await open(b, "HTTP://Example.COM/a?b#c", activates: false)
        let other = await open(b, "test-open:probe")
        let nothing = await open(b, "no address")
        let byNone = await open(c, "https://example.com")

        // Then
        #expect(web == .object(["value": .null]))
        #expect(machine.asked == ["web https://example.com/ true", "web http://example.com/a?b#c false"])
        #expect([other, nothing].map(refusal) == ["call UNSUPPORTED_URL", "call UNSUPPORTED_URL"])
        #expect(refusal(byNone) == "call REFUSED")
    }

    @Test("a file opens by its path for a mod with system.file-handlers, here or on localhost, where it decodes")
    func openFile() async {
        // Given
        // When
        let refused = await open(b, "file:///Users/me/a%20b.txt")
        let undecodedRefused = await open(b, "file:///Users/me/a%zz")
        let file = await open(a, "file:///Users/me/a%20b.txt")
        _ = await open(a, "file:///Users/me/a.txt", activates: false)
        _ = await open(a, "file://localhost/Users/me/b.txt")
        let remote = await open(a, "file://elsewhere/a.txt")
        let undecoded = [await open(a, "file:///Users/me/a%zz"), await open(a, "file:///Users/me/a%ff")]

        // Then
        #expect(refusal(refused) == "call NOT_PERMITTED" && refusal(undecodedRefused) == "call NOT_PERMITTED")
        #expect(file == .object(["value": .null]))
        #expect(machine.asked == [
            "file /Users/me/a b.txt true", "file /Users/me/a.txt false", "file /Users/me/b.txt true"
        ])
        #expect(([remote] + undecoded).map(refusal) == Array(repeating: "call UNSUPPORTED_URL", count: 3))
    }

    @Test("what runs the mods is told any mod at once, and its folders and the restart only one granted deckit.mods")
    func runtime() async {
        // Given
        // When
        let about = await b.ask("deckit-shell:runtime-about", sync: true)
        let folders = await a.ask("deckit-shell:runtime-folders")
        let restarted = await a.ask("deckit-shell:runtime-restart")
        let refused = [await b.ask("deckit-shell:runtime-folders"), await b.ask("deckit-shell:runtime-restart")]

        // Then
        #expect(about == .object(["value": .object([
            "version": .string("0.1.0"),
            "source": .string("abc"),
            "name": .string("deckit"),
            "home": .string("/Users/me"),
            "app": .string("Test 1.2.3"),
            "engines": .array([.object([
                "key": .string("test"), "name": .string("Test Engine"), "version": .string("4.5")
            ])])
        ])]))
        #expect(folders == .object(["value": .object([
            "mods": .string(folder.appending(path: "mods").path(percentEncoded: false)),
            "data": .string(folder.appending(path: "data").path(percentEncoded: false)),
            "log": .string(log.file.path(percentEncoded: false))
        ])]))
        #expect(restarted == .object(["value": .bool(true)]))
        #expect(refused.map(refusal) == ["call NOT_PERMITTED", "call NOT_PERMITTED"])
        #expect(machine.asked == ["restart"])
    }

    // MARK: - Private
    private func note(_ id: String, silent: Bool) -> JSONValue {
        .object(["id": .string(id), "title": .string("Title"), "body": .string("Body"), "silent": .bool(silent)])
    }

    private func open(_ page: FakePage, _ url: String, activates: Bool = true) async -> JSONValue {
        await page.ask("deckit-shell:open", .object(["url": .string(url), "activates": .bool(activates)]))
    }

    // The stage and kind an answer is refused with.
    private func refusal(_ answer: JSONValue) -> String? {
        guard let error = answer.members?["error"]?.members else { return nil }
        return "\(error["stage"]?.text ?? "") \(error["kind"]?.text ?? "")"
    }
}
