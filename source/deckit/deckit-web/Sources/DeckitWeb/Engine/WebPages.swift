//
//  WebPages.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import WebKit
import Deck
import DeckitWire
import DeckitSystem

// The web pages mods' pages show, main's side (deckit-shell/web/engine/main.js), each a page of its own, never on
// screen. A mod's page reaches only the web pages it shows, by the id each is handed out with; a mod's session is a
// data store of its own, named under the app's data `key` and deckit's `id`. A document takes the web pages it showed
// with it as it ends.
@MainActor
public final class WebPages {
    // MARK: - Property
    private typealias Web = Channels.WebEngine

    // The channels it declares as deckit's own.
    private static let channels = [
        Web.window,
        Web.load,
        Web.navigate,
        Web.state,
        Web.close,
        Web.changed,
        Web.closed,
        Web.leaving
    ]
    // A web session's name within its mod.
    private static let sessionName = /^[a-z0-9][a-z0-9-]{0,39}$/

    private let passage: Passage
    private let identity: Identity
    private let key: String
    private let id: String
    private var tabs: [Int: WebTab] = [:]
    private var sequence = 0

    // MARK: - Initializer
    public init(passage: Passage, identity: Identity, key: String, id: String) {
        self.passage = passage
        self.identity = identity
        self.key = key
        self.id = id
        passage.declare(Self.channels)
        passage.answer(Web.window) { [weak self] payload, page in
            guard let self else { throw CallError("the web is gone") }
            let tab = try open(in: page, session: Self.text(payload["name"]), inPage: false)
            let url = Self.text(payload["url"])
            if !Site.isBlank(url), let address = URL(string: url) { tab.load(address) }

            return .number(Double(tab.id))
        }
        passage.hear(Web.load) { [weak self] payload, page in
            guard let tab = self?.guest(of: page, payload), let url = URL(string: Self.text(payload["url"])) else {
                return
            }
            tab.load(url)
        }
        passage.hear(Web.navigate) { [weak self] payload, page in
            self?.guest(of: page, payload)?.navigate(Self.text(payload["to"]))
        }
        passage.hear(Web.state) { [weak self] payload, page in
            guard let self, let tab = guest(of: page, payload) else { return }
            report(tab)
        }
        passage.hear(Web.close) { [weak self] payload, page in
            guard let self, let tab = guest(of: page, payload) else { return }
            close(tab)
        }
    }

    // MARK: - Public
    // A web page in the mod's page `page` itself, of the mod's session `session`: what the element showing it attaches.
    // Answers its id.
    public func show(in page: any Page, session: String) throws -> Int {
        try open(in: page, session: session, inPage: true).id
    }

    // The view of the web page `id`, while it is there.
    public func view(of id: Int) -> WKWebView? {
        tabs[id]?.view
    }

    // MARK: - Private
    // Only a mod's page shows web pages, each of a session of the mod's.
    private func open(in page: any Page, session: String, inPage: Bool) throws -> WebTab {
        let mod = try identity.mod(from: page).id
        guard session.wholeMatch(of: Self.sessionName) != nil else {
            throw CallError("\"\(session)\" is no session's name", kind: "INVALID_ARGUMENT", stage: "call")
        }
        sequence += 1
        let store = ModPage.store(key: key, name: "persist:\(id):\(mod):\(session)")
        let tab = WebTab(id: sequence, mod: mod, session: session, inPage: inPage, embedder: page, store: store)
        tab.loading = { [weak self] tab, to, from, followed in
            self?.verdict(tab, to: to, from: from, followed: followed) ?? .refuse
        }
        tab.changed = { [weak self] tab in self?.report(tab) }
        tabs[tab.id] = tab
        identity.whenEnds(page) { [weak self, weak tab] _ in
            guard let self, let tab else { return }
            close(tab)
        }

        return tab
    }

    // A web page the sender shows, never another mod's.
    private func guest(of page: any Page, _ payload: [JSONName: JSONValue]) -> WebTab? {
        guard case let .number(id) = payload["id"], let tab = tabs[Int(id)], tab.embedder === page else { return nil }
        return tab
    }

    private func verdict(_ tab: WebTab, to: URL, from: URL?, followed: Bool) -> LoadVerdict {
        let files = tab.embedder.flatMap { page in identity.mod(of: page) }?.granted.contains("system.files") ?? false
        let to = to.absoluteString
        let verdict = Site.verdict(
            to: to,
            from: from?.absoluteString ?? "",
            inPage: tab.inPage,
            followed: followed,
            files: files
        )
        if verdict == .leave, let page = tab.embedder {
            passage.tell(page, on: Web.leaving, .object(["id": .number(Double(tab.id)), "url": .string(to)]))
        }

        return verdict
    }

    private func report(_ tab: WebTab) {
        guard let page = tab.embedder, tabs[tab.id] === tab else { return }
        passage.tell(page, on: Web.changed, .object(["id": .number(Double(tab.id)), "state": tab.state]))
    }

    private func close(_ tab: WebTab) {
        guard tabs.removeValue(forKey: tab.id) != nil else { return }
        tab.close()
        if let page = tab.embedder { passage.tell(page, on: Web.closed, .object(["id": .number(Double(tab.id))])) }
    }

    private static func text(_ value: JSONValue?) -> String {
        if case let .string(text) = value { return text }
        return ""
    }
}
