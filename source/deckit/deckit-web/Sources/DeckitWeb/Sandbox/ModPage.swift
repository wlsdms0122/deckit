//
//  ModPage.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import AppKit
import CryptoKit
import WebKit
import Deck

// What hears a mod's page: each tell it posts, and each ask, sync or not, answered with the value `asked` returns or
// refused with what it throws. The page waits on a sync ask until it is answered.
@MainActor
public protocol ModPageDelegate: AnyObject {
    func modPage(_ page: ModPage, told body: JSONValue, on channel: String)
    func modPage(_ page: ModPage, asked body: JSONValue, on channel: String) async throws -> JSONValue
}

// A mod's page at `deckit://<mod>.mod/`, served from the mod's folder, keeping what the web keeps in the data store
// `store`, every document of it starting with `script` in deckit's world, the page's own world seeing none of it.
@MainActor
public final class ModPage {
    // MARK: - Property
    // How many pages of each data store are open: a store is removed only once none is.
    private static var open: [UUID: Int] = [:]

    public let mod: String
    public let store: UUID
    public let view: WKWebView
    public weak var delegate: (any ModPageDelegate)?
    private let messages: Messages
    private var closed = false

    // MARK: - Initializer
    public init(mod: String, folder: URL, store: UUID, script: String) {
        self.mod = mod
        self.store = store
        let messages = Messages()
        self.messages = messages
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = WKWebsiteDataStore(forIdentifier: store)
        configuration.setURLSchemeHandler(
            ModScheme(folder: folder) { [messages] body, reply in messages.requested(body, reply: reply) },
            forURLScheme: ModScheme.name
        )
        let content = configuration.userContentController
        content.addUserScript(
            WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: Messages.world)
        )
        content.add(MessageHandler(messages), contentWorld: Messages.world, name: Messages.handler)
        view = WebPageView(frame: .zero, configuration: configuration)
        Self.open[store, default: 0] += 1
        messages.told = { [weak self] channel, body in
            guard let self else { return }
            delegate?.modPage(self, told: body, on: channel)
        }
        messages.asked = { [weak self] channel, body in
            guard let self, let delegate else { throw Unheard(channel: channel) }
            return try await delegate.modPage(self, asked: body, on: channel)
        }
    }

    // MARK: - Public
    public var address: URL { URL(string: "\(ModScheme.name)://\(mod).mod/")! }

    public func load() {
        view.load(URLRequest(url: address))
    }

    // `body` on `channel` to deckit's world, unless the page is closed.
    public func tell(_ body: JSONValue, on channel: String) {
        guard !closed else { return }
        view.callAsyncJavaScript(
            messages.tellSource(body, on: channel),
            arguments: [:],
            in: nil,
            in: Messages.world
        ) { _ in }
    }

    // The page stops and runs nothing more; once every page of its store is closed, the store may be removed.
    public func close() {
        guard !closed else { return }
        closed = true
        view.stopLoading()
        view.configuration.userContentController.removeAllScriptMessageHandlers()
        view.configuration.userContentController.removeAllUserScripts()
        view.removeFromSuperview()
        Self.open[store, default: 1] -= 1
        if Self.open[store] == 0 { Self.open[store] = nil }
    }

    // The data store named `name` under `key`, a key of the app's own data: a UUID made from them, as WebKit names a
    // data store, the same one deckit-electron/webkit names.
    public static func store(key: String, name: String) -> UUID {
        var bytes = Array(Insecure.SHA1.hash(data: Data("deckit-web:\(key):\(name)".utf8)).prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x50
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }

    // What the pages of `store` kept, taken. Refused while a page of it is open; WebKit refuses it too ("in use") until
    // a moment after every page of it is closed and let go.
    public static func remove(store: UUID) async throws {
        if open[store] != nil { throw StoreInUse(store: store) }
        try await WKWebsiteDataStore.remove(forIdentifier: store)
    }

    // MARK: - Private
}

// An ask of a page no delegate hears.
public struct Unheard: Error, CustomStringConvertible {
    public let channel: String
    public var description: String { "no \(channel)" }
}

// A data store asked to be removed while a page of it is open.
public struct StoreInUse: Error, CustomStringConvertible {
    public let store: UUID
    public var description: String { "a page of the data store \(store) is open" }
}

// What deckit's world posts, handed to the page's messages. WebKit holds its handler, which holds the messages, which
// hold the page only weakly, so a page is let go with its view.
@MainActor
private final class MessageHandler: NSObject, WKScriptMessageHandler {
    private let messages: Messages

    init(_ messages: Messages) {
        self.messages = messages
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let text = message.body as? String else { return }
        messages.posted(text)
    }
}
