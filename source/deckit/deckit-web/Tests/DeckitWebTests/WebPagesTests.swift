//
//  WebPagesTests.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
import Deck
import DeckitWire
import DeckitSystem
@testable import DeckitWeb

// The web pages a mod's page shows, over the passage, from cli/test/web.js: the mod's page is a fake that keeps what
// main tells it, and its web pages load files the test writes in its own folder, never shown.
@MainActor
@Suite(.serialized)
struct WebPagesTests {
    // MARK: - Property
    private let folder = FileManager.default.temporaryDirectory.appending(path: "web-pages-tests-\(UUID().uuidString)")

    // MARK: - Test
    @Test("what loads, and where")
    func verdicts() {
        // Given
        let verdict = { (to: String, from: String, inPage: Bool, followed: Bool, files: Bool) in
            Site.verdict(to: to, from: from, inPage: inPage, followed: followed, files: files)
        }

        // Then
        #expect(verdict("https://example.com", "", false, false, false) == .load)
        #expect(verdict("file:///a/a.txt", "", true, false, true) == .load)
        #expect(verdict("file:///a/a.txt", "", false, false, true) == .refuse)
        #expect(verdict("file:///a/a.txt", "", true, false, false) == .refuse)
        #expect(verdict("deckit://plain.mod/", "", true, false, true) == .refuse)
        #expect(verdict("https://a.com", "file:///a/a.html", true, false, true) == .leave)
        #expect(verdict("https://b.com", "https://a.com", true, false, false) == .load)
        #expect(verdict("zoommtg://x", "https://a.com", true, true, false) == .load)
        #expect(verdict("zoommtg://x", "https://a.com", true, false, false) == .refuse)
    }

    @Test("a load that fails is told by its kind, or none for a load stopped or refused")
    func failureKinds() {
        #expect(LoadFailure.kind(of: -1009) == "no-connection")
        #expect(LoadFailure.kind(of: -1003) == "host-not-found")
        #expect(LoadFailure.kind(of: -1004) == "refused")
        #expect(LoadFailure.kind(of: -1001) == "timed-out")
        #expect(LoadFailure.kind(of: -1100) == "other")
        #expect(LoadFailure.kind(of: -999) == nil)
        #expect(LoadFailure.kind(of: -1202) == nil)
    }

    @Test(
        "a web page loads, goes back and forward, tells its address, title and failure, and is its mod's alone",
        .timeLimit(.minutes(1))
    )
    func navigation() async throws {
        // Given
        let (web, files, plain) = try make()
        let first = try write("one.html", title: "One")
        let second = try write("two.html", title: "Two")
        let id = try web.show(in: files, session: "main")

        // When
        files.tell(Channels.WebEngine.load.name, ["id": .number(Double(id)), "url": .string(first.absoluteString)])
        let one = try await files.state(of: id) { state in state["title"] == .string("One") && !loading(state) }
        plain.tell(Channels.WebEngine.load.name, ["id": .number(Double(id)), "url": .string(second.absoluteString)])
        files.tell(Channels.WebEngine.load.name, ["id": .number(Double(id)), "url": .string(second.absoluteString)])
        let two = try await files.state(of: id) { state in state["title"] == .string("Two") && !loading(state) }
        files.tell(Channels.WebEngine.navigate.name, ["id": .number(Double(id)), "to": .string("back")])
        let back = try await files.state(of: id) { state in state["title"] == .string("One") && !loading(state) }
        files.tell(Channels.WebEngine.navigate.name, ["id": .number(Double(id)), "to": .string("forward")])
        let forward = try await files.state(of: id) { state in state["title"] == .string("Two") && !loading(state) }
        let missing = folder.appending(path: "none.html")
        files.tell(Channels.WebEngine.load.name, ["id": .number(Double(id)), "url": .string(missing.absoluteString)])
        let failed = try await files.state(of: id) { state in state["failure"] != .null && !loading(state) }
        files.tell(Channels.WebEngine.navigate.name, ["id": .number(Double(id)), "to": .string("back")])
        let behind = try await files.state(of: id) { state in state["failure"] == .null }
        let told = files.told.count
        plain.tell(Channels.WebEngine.state.name, ["id": .number(Double(id))])
        files.tell(Channels.WebEngine.state.name, ["id": .number(Double(id))])
        try await Task.sleep(for: .milliseconds(100))

        // Then
        #expect(one["url"] == .string(first.absoluteString) && one["canGoBack"] == .bool(false))
        #expect(two["url"] == .string(second.absoluteString), "a mod never loads another's web page")
        #expect(two["canGoBack"] == .bool(true) && two["canGoForward"] == .bool(false))
        #expect(back["canGoForward"] == .bool(true))
        #expect(forward["url"] == .string(second.absoluteString))
        #expect(failed["failure"] == .object(["url": .string(missing.absoluteString), "kind": .string("other")]))
        #expect(failed["url"] == .string(second.absoluteString) && failed["canGoBack"] == .bool(true))
        #expect(behind["title"] == .string("Two"), "a page held at a failure goes back to what it showed")
        #expect(files.told.count == told + 1 && plain.told.isEmpty, "a page's state is told only to its mod's page")
    }

    @Test("a window at no address is a blank page, a file never loads in one, and it goes with its document")
    func windows() async throws {
        // Given
        let (web, files, plain) = try make()
        let file = try write("one.html", title: "One")

        // When
        let window = { (name: String, url: String) in
            await files.ask(
                Channels.WebEngine.window.name,
                ["name": .string(name), "url": .string(url), "title": .string("")]
            )
        }
        let blank = await window("main", "")
        let filed = await window("main", file.absoluteString)
        let misnamed = await window("A", "")
        try await Task.sleep(for: .milliseconds(200))
        let id = try #require(filed.members?["value"]).number
        files.close()

        // Then
        #expect(blank.members?["value"] == .number(1))
        #expect(web.view(of: 2)?.url == nil, "a file never loads in a window")
        #expect(misnamed.members?["error"]?.members?["kind"] == .string("INVALID_ARGUMENT"))
        #expect(web.view(of: 1) == nil && web.view(of: 2) == nil && id == 2)
        #expect(files.told.filter { message in message.channel == Channels.WebEngine.closed.name }.count == 2)
        #expect(plain.told.isEmpty)
    }

    // MARK: - Private
    // The web pages, over a passage two fake mod's pages speak on: `files` granted system.files, `plain` nothing.
    private func make() throws -> (WebPages, Embedder, Embedder) {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let identity = Identity()
        let passage = Passage(identity: identity, log: Log(folder: folder.appending(path: "logs"), name: "test"))
        let web = WebPages(passage: passage, identity: identity, key: UUID().uuidString, id: "test")
        let files = Embedder(listener: passage)
        let plain = Embedder(listener: passage)
        identity.add(files, mod: PageMod(id: "files", granted: ["system.files"]))
        identity.add(plain, mod: PageMod(id: "plain", granted: []))

        return (web, files, plain)
    }

    private func write(_ name: String, title: String) throws -> URL {
        let file = folder.appending(path: name)
        try Data("<!doctype html><title>\(title)</title><p>\(title)</p>".utf8).write(to: file)
        return file
    }
}

private func loading(_ state: [JSONName: JSONValue]) -> Bool {
    state["loading"] == .bool(true)
}

// A mod's page that keeps what main tells it; the test speaks for it through its listener.
@MainActor
private final class Embedder: Page {
    // MARK: - Property
    weak var listener: (any PageListener)?
    var isGone = false
    private(set) var told: [JSONValue] = []

    // MARK: - Initializer
    init(listener: any PageListener) {
        self.listener = listener
    }

    // MARK: - Lifecycle
    func load() {}

    func tell(_ message: JSONValue) {
        told.append(message)
    }

    func close() {
        isGone = true
        listener?.page(self, ended: .destroyed)
    }

    // MARK: - Public
    func tell(_ channel: String, _ payload: [JSONName: JSONValue]) {
        listener?.page(self, told: .object(["channel": .string(channel), "payload": .object(payload)]))
    }

    func ask(_ channel: String, _ payload: [JSONName: JSONValue]) async -> JSONValue {
        let message = JSONValue.object(["channel": .string(channel), "payload": .object(payload)])
        return await listener?.page(self, asked: message, sync: false) ?? .null
    }

    // The state last told of the web page `id` once `holds` holds of it, waited for 10 s at most.
    func state(of id: Int, _ holds: ([JSONName: JSONValue]) -> Bool) async throws -> [JSONName: JSONValue] {
        for _ in 0..<500 {
            let last = told.last { message in
                message.channel == Channels.WebEngine.changed.name && message.payload["id"] == .number(Double(id))
            }
            if let state = last?.payload["state"]?.members, holds(state) { return state }
            try await Task.sleep(for: .milliseconds(20))
        }
        throw Unheard(channel: "\(Channels.WebEngine.changed.name) of \(id)")
    }
}

extension JSONValue {
    fileprivate var members: [JSONName: JSONValue]? {
        if case let .object(members) = self { return members }
        return nil
    }

    fileprivate var number: Int? {
        if case let .number(number) = self { return Int(number) }
        return nil
    }

    fileprivate var channel: String? {
        if case let .string(name) = members?["channel"] { return name }
        return nil
    }

    fileprivate var payload: [JSONName: JSONValue] {
        members?["payload"]?.members ?? [:]
    }
}
