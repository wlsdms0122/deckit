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
// with it as it ends. What they download is written to `downloads` and kept in `keeping`; a download is opened by
// `opening`.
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
        Web.leaving,
        Web.allow,
        Web.revoke,
        Web.permit,
        Web.asking,
        Web.mute,
        Web.find,
        Web.stopFind,
        Web.found
    ]
    // A web session's name within its mod.
    private static let sessionName = /^[a-z0-9][a-z0-9-]{0,39}$/

    private let passage: Passage
    private let identity: Identity
    private let key: String
    private let id: String
    private var tabs: [Int: WebTab] = [:]
    private var sequence = 0
    // mod|session|origin|permission: what a mod let a site have in one of its sessions, until the app quits. A refusal
    // is not kept, so a page refused by mistake can ask again once reloaded.
    private var granted: Set<String> = []
    private var questions: [Int: Question] = [:]
    // web page id|origin|sorted permissions -> the question up for them
    private var questionFor: [String: Int] = [:]
    private var asks = 0
    private let downloads: WebDownloads

    // MARK: - Initializer
    public init(
        passage: Passage,
        identity: Identity,
        key: String,
        id: String,
        keeping: any WebKeeping,
        downloads: URL,
        opening: Opening
    ) {
        self.passage = passage
        self.identity = identity
        self.key = key
        self.id = id
        self.downloads = WebDownloads(
            passage: passage,
            identity: identity,
            keeping: keeping,
            folder: downloads,
            opening: opening
        )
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
        passage.hear(Web.mute) { [weak self] payload, page in
            self?.guest(of: page, payload)?.mute(payload["on"] == .bool(true))
        }
        passage.hear(Web.find) { [weak self] payload, page in
            self?.guest(of: page, payload)?.find(
                Self.text(payload["text"]),
                start: payload["start"] == .bool(true),
                back: payload["back"] == .bool(true),
                matchCase: payload["matchCase"] == .bool(true)
            )
        }
        passage.hear(Web.stopFind) { [weak self] payload, page in
            self?.guest(of: page, payload)?.stopFind(keepSelection: payload["keepSelection"] == .bool(true))
        }
        passage.answer(Web.allow) { [weak self] payload, page in
            try self?.change("allow", from: page, payload) { key in _ = self?.granted.insert(key) }
            return .null
        }
        // A page already holding a stream keeps it, and one told "granted" keeps believing it: the mod reloads its
        // pages of that origin.
        passage.answer(Web.revoke) { [weak self] payload, page in
            try self?.change("revoke", from: page, payload) { key in _ = self?.granted.remove(key) }
            return .null
        }
        passage.hear(Web.permit) { [weak self] payload, page in
            guard let self, case let .number(id) = payload["ask"], questions[Int(id)]?.embedder === page else { return }
            settle(Int(id), payload["allow"] == .bool(true))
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

    // Whether a site may have `name` in `session`, or in one that is no mod's for nil: what it is let have without
    // asking, or what the mod let it have when it is asked, each only while the mod is granted the permission of the
    // system's that guards it, where one does.
    func permits(_ session: WebSession?, origin: String, name: String) -> Bool {
        let rule = SitePermission.rule(of: name)
        if rule == .refuse || !reaches(session?.mod, name) { return false }
        if rule != .ask { return true }
        guard let session else { return false }

        return granted.contains(Self.key(session, Site.origin(of: origin), name))
    }

    // The sites that may have `name` in `session`.
    func permitted(_ session: WebSession, name: String) -> [String] {
        guard reaches(session.mod, name) else { return [] }
        let prefix = "\(session.mod)|\(session.name)|"
        let suffix = "|\(name)"

        return granted.filter { key in key.hasPrefix(prefix) && key.hasSuffix(suffix) }
            .map { key in String(key.dropFirst(prefix.count).dropLast(suffix.count)) }
            .sorted()
    }

    // What a site in the web page `id` asks: refused when it asks for nothing the web engine names, for something it
    // is never let have, or for something the mod showing it is not granted the permission of the system's that guards
    // it, let through when it is all it is let have without asking, and otherwise asked of the mod showing it.
    func request(from embedder: any Page, id: Int, origin: String, permissions: [String]) async -> Bool {
        let rules = permissions.map(SitePermission.rule(of:))
        if permissions.isEmpty || rules.contains(where: { rule in rule == .refuse || rule == .checked }) {
            return false
        }
        let mod = identity.mod(of: embedder)?.id
        guard permissions.allSatisfy({ name in reaches(mod, name) }) else { return false }
        if rules.allSatisfy({ rule in rule == .allow }) { return true }

        return await ask(embedder, id: id, origin: origin, permissions: permissions)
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
        tab.requesting = { [weak self] tab, origin, permissions in
            guard let self, let page = tab.embedder else { return false }
            return await request(from: page, id: tab.id, origin: origin, permissions: permissions)
        }
        tab.found = { [weak self] tab, matches, active in
            guard let self, let page = tab.embedder, tabs[tab.id] === tab else { return }
            let found: [JSONName: JSONValue] = [
                "id": .number(Double(tab.id)),
                "matches": .number(Double(matches)),
                "active": .number(Double(active)),
                "final": .bool(true)
            ]
            passage.tell(page, on: Web.found, .object(found))
        }
        tab.downloading = { [weak self] tab, download in self?.downloads.adopt(download, from: tab) }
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
        for (id, question) in questions where question.tab == tab.id { settle(id, false) }
        downloads.closed(tab.id)
        if let page = tab.embedder { passage.tell(page, on: Web.closed, .object(["id": .number(Double(tab.id))])) }
    }

    // Whether a site of the mod `mod`, or of no mod's for nil, may have `name` as the system guards it: always where no
    // permission of the system's guards it, else only while the mod is granted that permission.
    private func reaches(_ mod: String?, _ name: String) -> Bool {
        guard let guarded = SitePermission.guardOf(name) else { return true }
        guard let mod, let page = identity.page(of: mod) else { return false }

        return identity.mod(of: page)?.granted.contains(guarded) ?? false
    }

    // What the mod in `page` lets sites have in one of its sessions, changed by `apply` of each entry's key, each entry
    // `{ origin, permission }`: `origin` a web origin, and `permission` one a site is asked for. Nothing changes where
    // one entry is not of that shape.
    private func change(
        _ member: String,
        from page: any Page,
        _ payload: [JSONName: JSONValue],
        apply: (String) -> Void
    ) throws {
        let mod = try identity.mod(from: page).id
        let name = Self.text(payload["name"])
        guard name.wholeMatch(of: Self.sessionName) != nil else {
            throw CallError("\"\(name)\" is no session's name", kind: "INVALID_ARGUMENT", stage: "call")
        }
        guard case let .array(entries) = payload["entries"] else { throw Self.invalid(member, "entries is no array") }
        var keys: [String] = []
        for (index, entry) in entries.enumerated() {
            guard case let .object(fields) = entry else { throw Self.invalid(member, "entries[\(index)] is no table") }
            guard case let .string(origin) = fields["origin"], case let .string(permission) = fields["permission"]
            else {
                throw Self.invalid(member, "entries[\(index)] is { origin, permission }, each a string")
            }
            if Site.origin(of: origin) != origin {
                throw Self.invalid(member, "entries[\(index)] has \(origin), no web origin")
            }
            if !SitePermission.isAsked(permission) {
                throw Self.invalid(member, "entries[\(index)] has \(permission), no permission a site is asked for")
            }
            keys.append(Self.key(WebSession(mod: mod, name: name), origin, permission))
        }
        keys.forEach(apply)
    }

    // One question per web page, site and set of permissions: a page asking again before it is answered joins the
    // question already up. Only a mod holding system.site-permissions is asked; for any other the site is refused.
    // A question whose web page closes is refused.
    private func ask(_ embedder: any Page, id: Int, origin: String, permissions: [String]) async -> Bool {
        let decides = identity.mod(of: embedder)?.granted.contains("system.site-permissions") ?? false
        guard !origin.isEmpty, !permissions.isEmpty, decides, let tab = tabs[id] else { return false }
        let session = WebSession(mod: tab.mod, name: tab.session)
        if permissions.allSatisfy({ name in granted.contains(Self.key(session, origin, name)) }) { return true }
        let key = ([String(id), origin] + permissions.sorted()).joined(separator: "|")

        return await withCheckedContinuation { waiting in
            if let up = questionFor[key] {
                questions[up]?.waiting.append(waiting)
                return
            }
            asks += 1
            questions[asks] = Question(embedder: embedder, key: key, tab: id, waiting: [waiting])
            questionFor[key] = asks
            passage.tell(
                embedder,
                on: Web.asking,
                .object([
                    "id": .number(Double(id)),
                    "ask": .number(Double(asks)),
                    "origin": .string(origin),
                    "permissions": .array(permissions.map(JSONValue.string))
                ])
            )
        }
    }

    private func settle(_ id: Int, _ allowed: Bool) {
        guard let question = questions.removeValue(forKey: id) else { return }
        questionFor[question.key] = nil
        for waiting in question.waiting { waiting.resume(returning: allowed) }
    }

    // A mod's id and a session's name hold no `|`.
    private static func key(_ session: WebSession, _ origin: String, _ permission: String) -> String {
        "\(session.mod)|\(session.name)|\(origin)|\(permission)"
    }

    private static func invalid(_ member: String, _ problem: String) -> CallError {
        CallError("web.session.\(member): \(problem)", kind: "INVALID_ARGUMENT", stage: "call")
    }

    private static func text(_ value: JSONValue?) -> String {
        if case let .string(text) = value { return text }
        return ""
    }
}

// A web session of a mod's, by its name.
struct WebSession: Hashable {
    let mod: String
    let name: String
}

// What a site asks the mod's page `embedder` showing the web page `tab`, and who waits for the answer.
@MainActor
private struct Question {
    weak var embedder: (any Page)?
    let key: String
    let tab: Int
    var waiting: [CheckedContinuation<Bool, Never>]
}
