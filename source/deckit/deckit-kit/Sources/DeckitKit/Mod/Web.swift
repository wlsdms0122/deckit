//
//  Web.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire

// `web`, the mod's web sessions and downloads, where the app puts the web engine on deckit: each a request on the
// channel a page's web handle sends, refused as the app refuses it, and ENDED once the lifecycle has ended.
@MainActor
public final class WebHandle {
    // MARK: - Property
    // A web session's name within its mod.
    private static let sessionName = /^[a-z0-9][a-z0-9-]{0,39}$/

    public private(set) lazy var downloads = Downloads(handle)
    private unowned let handle: DeckitHandle
    private var made: [String: WebSession] = [:]

    // MARK: - Initializer
    init(_ handle: DeckitHandle) {
        self.handle = handle
    }

    // MARK: - Public
    // The session `name`, the same one for a name in the lifecycle; INVALID_ARGUMENT for a name that names none.
    public func session(_ name: String) throws -> WebSession {
        guard name.wholeMatch(of: Self.sessionName) != nil else {
            throw DeckitError.call("INVALID_ARGUMENT", "web.session: \"\(name)\" is no session's name")
        }
        if let session = made[name] { return session }
        let session = WebSession(name: name, handle: handle)
        made[name] = session

        return session
    }

    // MARK: - Internal
    func heard(_ channel: String, _ body: JSONValue) {
        guard channel == Channels.WebEngine.downloaded.name else { return }
        downloads.changed(Value(body))
    }

    func cut() {
        downloads.cut()
    }

    // MARK: - Private
}

// A web session of the mod's own, its cookies shared by its pages and nobody else's.
@MainActor
public final class WebSession {
    // MARK: - Property
    // The statuses an answer has no body for.
    private static let bodiless: Set<Double> = [101, 103, 204, 205, 304]

    public let name: String
    private unowned let handle: DeckitHandle

    // MARK: - Initializer
    init(name: String, handle: DeckitHandle) {
        self.name = name
        self.handle = handle
    }

    // MARK: - Public
    // What the session stored taken: its cookies and the site data its pages kept.
    public func clear() async throws {
        _ = try await handle.ask(Channels.WebEngine.clear, ["name": .string(name)])
    }

    // A request sent as the session's pages send it, with its cookies: `headers` `[name, value]` pairs, `body` the
    // bytes in base64, `redirect` follow, error or manual. Answers `{ url, status, headers, body, redirected }`, `body`
    // left out for a status that has none.
    public func fetch(
        _ url: String,
        method: String = "GET",
        headers: [(String, String)] = [],
        body: String? = nil,
        redirect: String = "follow"
    ) async throws -> Value {
        var asked: [JSONName: JSONValue] = [
            "name": .string(name),
            "url": .string(url),
            "method": .string(method),
            "headers": .array(headers.map { name, value in .array([.string(name), .string(value)]) }),
            "redirect": .string(redirect)
        ]
        if let body { asked["body"] = .string(body) }
        guard case var .object(answer) = Value(try await handle.ask(Channels.WebEngine.fetch, asked)) else {
            return .null
        }
        if case let .number(status)? = answer["status"], Self.bodiless.contains(status) { answer["body"] = nil }

        return .object(answer)
    }

    // The certificates of `entries` trusted in the session.
    public func trust(_ entries: [(host: String, fingerprint: String)]) async throws {
        let entries = entries.map { entry in
            JSONValue.object(["host": .string(entry.host), "fingerprint": .string(entry.fingerprint)])
        }
        _ = try await handle.ask(Channels.WebEngine.trust, ["name": .string(name), "entries": .array(entries)])
    }

    // What each site of `entries` may have in the session: a permission a site is asked for, or `open:<scheme>`.
    public func allow(_ entries: [(origin: String, permission: String)]) async throws {
        _ = try await handle.ask(Channels.WebEngine.allow, ["name": .string(name), "entries": Self.sites(entries)])
    }

    public func revoke(_ entries: [(origin: String, permission: String)]) async throws {
        _ = try await handle.ask(Channels.WebEngine.revoke, ["name": .string(name), "entries": Self.sites(entries)])
    }

    // MARK: - Private
    private static func sites(_ entries: [(origin: String, permission: String)]) -> JSONValue {
        .array(entries.map { entry in
            .object(["origin": .string(entry.origin), "permission": .string(entry.permission)])
        })
    }
}

// What the mod's web pages downloaded, each `{ id, url, name, path, state, received, expected, error, started }`.
@MainActor
public final class Downloads {
    // MARK: - Property
    private unowned let handle: DeckitHandle
    private var listeners: [Int: @MainActor (Value) -> Void] = [:]
    private var next = 0
    private var isCut = false

    // MARK: - Initializer
    init(_ handle: DeckitHandle) {
        self.handle = handle
    }

    // MARK: - Public
    // The downloads, newest first.
    public func list() async throws -> Value {
        Value(try await handle.ask(Channels.WebEngine.downloads, [:]))
    }

    // `listener` hears a download each time it changes, until its off or the lifecycle's end.
    public func onChange(_ listener: @escaping @MainActor (Value) -> Void) throws -> Off {
        guard !isCut else {
            throw DeckitError.call("ENDED", "web.downloads.onChange: the lifecycle it was made for has ended")
        }
        next += 1
        let id = next
        listeners[id] = listener

        return Off { [weak self] in self?.listeners[id] = nil }
    }

    // Answered once the download `id` under way is stopped, or once it is known there is none.
    public func cancel(_ id: String) async throws {
        _ = try await handle.ask(Channels.WebEngine.cancelDownload, ["id": .string(id)])
    }

    // Whether there was a download `id` to forget; its file stays.
    public func remove(_ id: String) async throws -> Bool {
        try await handle.ask(Channels.WebEngine.removeDownload, ["id": .string(id)]) == .bool(true)
    }

    // Whether the finished download `id`'s file opened in its app.
    public func open(_ id: String) async throws -> Bool {
        try await handle.ask(Channels.WebEngine.openDownload, ["id": .string(id)]) == .bool(true)
    }

    // MARK: - Internal
    func changed(_ download: Value) {
        for listener in listeners.values {
            listener(download)
        }
    }

    func cut() {
        listeners = [:]
        isCut = true
    }

    // MARK: - Private
}
