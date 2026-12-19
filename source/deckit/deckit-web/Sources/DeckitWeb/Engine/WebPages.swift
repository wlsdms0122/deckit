//
//  WebPages.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import WebKit
import Deck
import Deckit
import DeckitWire
import DeckitSystem

// The web pages mods' pages show, main's side (deckit-shell/web/engine/main.js), each a page of its own, on screen
// only where shown apart (`showApart`). A mod's page reaches only the web pages it shows, by the id each is handed
// out with; a mod's session is a data store of its own, named under the app's data `key` and deckit's `id`. A
// document takes the web pages it showed with it as it ends. What they download is written to `downloads` and kept
// in `keeping`; a download, and an app's address a site goes to, is opened by `opening`; a site's clipboard is
// `clipboard`. The sessions a mod used are kept in `keeping` too, so their data goes with the mod. A request fetched
// through a session goes where `reaching` lets it. Every document of a web page starts with `reader` where given.
@MainActor
public final class WebPages {
    // MARK: - Property
    private typealias Web = Channels.WebEngine

    // The channels it declares as deckit's own.
    private static let channels = [
        Web.window,
        Web.show,
        Web.place,
        Web.focus,
        Web.zoom,
        Web.load,
        Web.navigate,
        Web.state,
        Web.close,
        Web.changed,
        Web.closed,
        Web.pressed,
        Web.leaving,
        Web.opening,
        Web.notified,
        Web.clickNotification,
        Web.allow,
        Web.revoke,
        Web.permit,
        Web.asking,
        Web.mute,
        Web.find,
        Web.stopFind,
        Web.found,
        Web.fetch,
        Web.clear,
        Web.trust,
        Web.refused
    ]
    // The permissions the web engine checks, as a person reads them before installing.
    public static let permissions = [
        Permission(
            id: "system.files",
            name: "Files",
            description: "It can open files in its own pages, where it can read what they hold."
        ),
        Permission(
            id: "system.network",
            name: "Network",
            description: "It can read any address on the web or your network, "
                + "past the rules that keep one site from reading another."
        ),
        Permission(
            id: "system.certificates",
            name: "Certificates",
            description: "It can accept a certificate that cannot be verified, for one site, so that site's pages load."
        ),
        Permission(
            id: "system.site-permissions",
            name: "Site Permissions",
            description: "It can let a site's pages use the camera, the microphone, notifications, your location, "
                + "the apps links open in and, as far as its clipboard permissions reach, what you copied, "
                + "and take that back."
        )
    ]
    // The state's key: mod id -> the names of the web sessions it used.
    private static let sessions = "web-sessions"
    // A cookie with no expiry would sign the person out of every site at each launch; a browser restoring its session
    // keeps them, so here it is given a lifetime.
    private static let cookieLifetime: TimeInterval = 60 * 60 * 24 * 14
    // `fetch` reads in the app's process, and a huge answer would be held whole there.
    private static let fetchLimit = 4 * 1024 * 1024
    // A web session's name within its mod.
    private static let sessionName = /^[a-z0-9][a-z0-9-]{0,39}$/

    private let passage: Passage
    private let identity: Identity
    private let key: String
    private let id: String
    private var tabs: [Int: WebTab] = [:]
    private var sequence = 0
    // What shows a web page a mod's page shows apart (`WebApart`), as the host app hands it; with none, it is shown
    // nowhere.
    public var showApart: ((WebApart) -> Void)?
    // Who is told of a web page laid in a mod's page as it is placed (`placeOf`) or pressed in.
    public var placed: ((any Page) -> Void)?
    public var pressed: ((any Page) -> Void)?
    // Who hands a web page laid in a page the keyboard, as its window's gate lets it; nil, it is taken as any view's.
    public var handKeyboard: ((NSView) -> Void)?
    // The content of the window `id` of a page's that lays none of its own, where a web page it shows is laid, as the
    // host app holds it; nil where it holds none.
    public var windowContent: ((any Page, Int) -> (page: AnyObject, view: NSView)?)?
    // Where each web page laid in a mod's page shows, by id: the page its element is in and its frame there.
    private var places: [Int: Place] = [:]
    // The web page whose element holds the focus of the document it is laid in, by that document's view.
    private var holding: [ObjectIdentifier: Int] = [:]
    // The windows handed to their mod's pages that none has shown yet, by id.
    private var handed: Set<Int> = []
    // The web pages shown apart, by id.
    private var aparts: [Int: WebApart] = [:]
    // mod|session|origin|permission: what a mod let a site have in one of its sessions, until the app quits. A refusal
    // is not kept, so a page refused by mistake can ask again once reloaded.
    private var granted: Set<String> = []
    private var questions: [Int: Question] = [:]
    // web page id|origin|sorted permissions -> the question up for them
    private var questionFor: [String: Int] = [:]
    private var asks = 0
    // mod|session|host|fingerprint: a certificate a mod trusts in one of its sessions, until the app quits.
    private var trusted: Set<String> = []
    // The same key -> the web pages refused under it -> the address each was loading.
    private var refused: [String: [Int: String]] = [:]
    private var stores: [WebSession: WKWebsiteDataStore] = [:]
    private var keepers: [WebSession: CookieKeeper] = [:]
    private let keeping: any WebKeeping
    private let reaching: (any WebReaching)?
    private let downloads: WebDownloads
    private let opening: Opening
    private let clipboard: any MachineClipboard
    private let dialogs: WebDialogs?
    private let reader: String?

    // MARK: - Initializer
    public init(
        passage: Passage,
        identity: Identity,
        key: String,
        id: String,
        keeping: any WebKeeping,
        downloads: URL,
        opening: Opening,
        clipboard: any MachineClipboard,
        reaching: (any WebReaching)? = nil,
        dialogs: WebDialogs? = nil,
        reader: String? = nil
    ) {
        self.passage = passage
        self.dialogs = dialogs
        self.reader = reader
        self.reaching = reaching
        self.identity = identity
        self.key = key
        self.id = id
        self.keeping = keeping
        self.opening = opening
        self.clipboard = clipboard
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
            if let showApart {
                let title = Self.text(payload["title"])
                let apart = WebApart(view: tab.view, page: tab, embedder: page, title: title) { [weak self, weak tab] in
                    if let tab { self?.close(tab) }
                }
                tab.pressed = { [weak apart] _ in apart?.pressed() }
                aparts[tab.id] = apart
                showApart(apart)
            }

            return .number(Double(tab.id))
        }
        passage.answer(Web.show) { [weak self] payload, page in
            guard let self else { throw CallError("the web is gone") }
            let tab = try open(in: page, session: Self.text(payload["name"]), inPage: true)
            lay(tab)
            let url = Self.text(payload["url"])
            if !Site.isBlank(url), let address = URL(string: url) { tab.load(address) }

            return .number(Double(tab.id))
        }
        passage.hear(Web.place) { [weak self] payload, page in
            guard let self, let tab = guest(of: page, payload), case let .number(window) = payload["window"],
                case let .object(frame) = payload["frame"]
            else {
                return
            }
            let over = windowContent?(page, Int(window))
            let rect = Self.rect(frame, in: over?.view)
            place(tab, over: over, frame: rect, visible: payload["visible"] == .bool(true))
        }
        passage.hear(Web.focus) { [weak self] payload, page in
            guard let self, let tab = guest(of: page, payload) else { return }
            if payload["on"] == .bool(true) {
                hand(tab.view)
            } else {
                unhold(tab)
                tab.view.window?.makeFirstResponder(tab.view.superview)
            }
        }
        passage.hear(Web.zoom) { [weak self] payload, page in
            guard case let .number(factor) = payload["factor"], factor > 0 else { return }
            self?.guest(of: page, payload)?.view.pageZoom = factor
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
        passage.hear(Web.clickNotification) { [weak self] payload, page in
            guard case let .number(notification) = payload["notification"] else { return }
            self?.guest(of: page, payload)?.click(Int(notification))
        }
        passage.answer(Web.allow) { [weak self] payload, page in
            try self?.change("allow", from: page, payload) { key in _ = self?.granted.insert(key) }
            self?.tabs.values.forEach { tab in tab.recheck() }
            return .null
        }
        // A page already holding a stream keeps it, and one told "granted" keeps believing it: the mod reloads its
        // pages of that origin.
        passage.answer(Web.revoke) { [weak self] payload, page in
            try self?.change("revoke", from: page, payload) { key in _ = self?.granted.remove(key) }
            return .null
        }
        // A request that is not answered is refused with its kind, or REFUSED.
        passage.answer(Web.fetch) { [weak self] payload, page in
            guard let self else { throw CallError("the web is gone") }
            let session = try session(of: page, payload)
            let url = Self.text(payload["url"])
            guard Site.isWeb(url) else { throw Self.invalid("fetch", "\(url) is no web address") }
            if let address = URL(string: url) { try reaching?.reach(address) }
            use(session)

            return try await WebFetch(store: store(of: session), limit: Self.fetchLimit).answer(payload)
        }
        // A session the mod never used holds nothing, and is not recorded by being cleared.
        passage.answer(Web.clear) { [weak self] payload, page in
            guard let self else { throw CallError("the web is gone") }
            let session = try session(of: page, payload)
            guard used(by: session.mod).contains(session.name) else { return .null }
            await clear(session)

            return .null
        }
        passage.answer(Web.trust) { [weak self] payload, page in
            try self?.trust(from: page, payload)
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

    // The ids of the web pages the mod's page `page` shows, in the page or apart.
    public func shown(by page: any Page) -> Set<Int> {
        Set(tabs.values.filter { tab in tab.embedder === page }.map(\.id))
    }

    // The mod's page that shows web page `page`, or nil for a page no mod's page shows.
    public func pageFor(_ page: any Page) -> (any Page)? {
        tabs.values.first { tab in tab === page }?.embedder
    }

    // Where web page `page` laid in a mod's page shows, the page its element is in and its frame there: nil for one
    // shown apart, not visible, or over a page closed.
    public func placeOf(_ page: any Page) -> (over: AnyObject, frame: CGRect)? {
        guard let tab = page as? WebTab, let place = places[tab.id], let over = place.over else { return nil }
        return (over, place.frame)
    }

    // Whether `view` is the view of a web page laid in a mod's page.
    public func isLaid(_ view: NSView) -> Bool {
        tabs.values.contains { tab in tab.view === view && tab.embedder != nil && aparts[tab.id] == nil }
    }

    // The keyboard handed to `view`: a web page's laid in a page by `handKeyboard`, any other as it takes it.
    public func hand(_ view: WKWebView) {
        guard isLaid(view), let handKeyboard else { return view.takeKeyboard() }
        handKeyboard(view)
    }

    // The ids of the web pages open.
    public var ids: [Int] {
        tabs.keys.sorted()
    }

    // The view of the web page `id`, while it is there.
    public func view(of id: Int) -> WKWebView? {
        tabs[id]?.view
    }

    // `event`, a key down the web page whose view holds `view` did not handle, to the page its element is in, as a
    // cancelable `keydown` at that page's element with the keyboard, in deckit's world: taken where one cancelled it,
    // else on to the page that page's element is in, and past the top to `otherwise`, as too where it cannot be
    // dispatched. False for a view of no web page laid in a page, left to the caller.
    public func passOn(_ event: NSEvent, from view: NSView, otherwise: @escaping @MainActor (NSEvent) -> Void) -> Bool {
        let tab = tabs.values.first { tab in view === tab.view || view.isDescendant(of: tab.view) }
        guard let tab, places[tab.id]?.over != nil else { return false }
        passUp(event, from: tab, otherwise: otherwise)

        return true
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

    // What a document of `session` has as it starts, of the names it reads then: true where every site has it, else
    // the sites that have it.
    func held(_ session: WebSession) -> JSONValue {
        let names = ["notifications", "clipboard-read", "clipboard-write"]
        return .object(Dictionary(uniqueKeysWithValues: names.map { name in
            let every = SitePermission.rule(of: name) == .allow && reaches(session.mod, name)
            let held: JSONValue = every ? .bool(true) : .array(permitted(session, name: name).map(JSONValue.string))
            return (JSONName(name), held)
        }))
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

    // Whether the web engine keeps anything of the mod `mod`: a session it used, a download, what it let a site have,
    // or a certificate it trusted.
    public func kept(_ mod: String) -> Bool {
        let prefix = "\(mod)|"
        return !used(by: mod).isEmpty || downloads.holds(mod) || granted.contains { key in key.hasPrefix(prefix) }
            || trusted.contains { key in key.hasPrefix(prefix) }
    }

    // What a mod kept of the web: its downloads, what it let sites have, the certificates it trusted, and what the
    // sessions it used stored. The record of the sessions is read again once they are cleared, so what another mod
    // used meanwhile stays.
    public func erase(_ mod: String) async {
        let prefix = "\(mod)|"
        downloads.forget(mod)
        granted = granted.filter { key in !key.hasPrefix(prefix) }
        trusted = trusted.filter { key in !key.hasPrefix(prefix) }
        for name in used(by: mod) {
            await clear(WebSession(mod: mod, name: name))
        }
        guard case var .object(mods) = keeping.read(Self.sessions) else { return }
        mods[JSONName(mod)] = nil
        keeping.write(Self.sessions, .object(mods))
    }

    // MARK: - Private
    // Only a mod's page shows web pages, each of a session of the mod's.
    private func open(in page: any Page, session name: String, inPage: Bool) throws -> WebTab {
        let session = try session(of: page, name)
        use(session)
        sequence += 1

        return adopt(
            WebTab(
                id: sequence,
                mod: session.mod,
                session: session.name,
                inPage: inPage,
                embedder: page,
                store: store(of: session),
                reader: reader
            ),
            in: page
        )
    }

    // A web page the mod's page `page` shows, which goes with its document.
    private func adopt(_ tab: WebTab, in page: any Page) -> WebTab {
        tab.asking = { [weak self] tab, dialog in await self?.dialogs?.ask(tab, dialog) }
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
        tab.trusting = { [weak self] tab, certificate in self?.trusts(tab, certificate) ?? false }
        tab.goingOut = { [weak self] tab, url, origin in
            guard let self, let page = tab.embedder else { return }
            Task { await self.openApp(from: page, id: tab.id, url: url, origin: Site.origin(of: origin)) }
        }
        tab.windowOpen = { [weak self] tab, url, origin, activates, configuration in
            self?.windowOpen(tab, url: url, origin: origin, activates: activates, configuration: configuration)
        }
        tab.closing = { [weak self] tab in
            if tab.inPage { Self.told(tab, "close") }
            self?.close(tab)
        }
        tab.notifying = { [weak self] tab, origin, notification, body in
            self?.notified(tab, origin: origin, notification: notification, body) ?? false
        }
        tab.permitting = { [weak self] tab, origin, name in
            self?.permits(WebSession(mod: tab.mod, name: tab.session), origin: origin, name: name) ?? false
        }
        tab.held = { [weak self] tab in self?.held(WebSession(mod: tab.mod, name: tab.session)) ?? .object([:]) }
        tab.reading = { [weak self] tab, origin in await self?.readClipboard(tab, origin: origin) }
        tab.writing = { [weak self] tab, origin, text in
            await self?.writeClipboard(tab, origin: origin, text) ?? false
        }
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

    // A web page's window.open, which WebKit lets through only just after a key or mouse press in it. An app's address
    // is the same question as one gone to, asked as the opening frame's. A file page's popup would share its session,
    // so it is none, and an address it opens is handed to its mod's page (`opening`) to open. Any other is a web page
    // of the opener's session in the mod's page, handed to it as one (`opening` with `page`).
    private func windowOpen(
        _ opener: WebTab,
        url: String,
        origin: String,
        activates: Bool,
        configuration: WKWebViewConfiguration
    ) -> WebTab? {
        guard let page = opener.embedder, tabs[opener.id] === opener else { return nil }
        let blank = Site.isBlank(url)
        if !blank, !Site.isWeb(url) {
            Task { await openApp(from: page, id: opener.id, url: url, origin: Site.origin(of: origin)) }
            return nil
        }
        var told: [JSONName: JSONValue] = [
            "id": .number(Double(opener.id)),
            "url": .string(url),
            "activates": .bool(activates)
        ]
        if Site.isFile(opener.view.url?.absoluteString ?? "") {
            if !blank { passage.tell(page, on: Web.opening, .object(told)) }
            return nil
        }
        sequence += 1
        let session = WebSession(mod: opener.mod, name: opener.session)
        let tab = adopt(
            WebTab(
                id: sequence,
                mod: session.mod,
                session: session.name,
                inPage: true,
                embedder: page,
                store: store(of: session),
                reader: reader,
                configuration: configuration
            ),
            in: page
        )
        told["page"] = .number(Double(tab.id))
        handed.insert(tab.id)
        passage.tell(page, on: Web.opening, .object(told))

        return tab
    }

    // An app's address a site in the web page `id` goes to, by a link or window.open, opened in its app once the mod
    // lets the site have that app, asked as `origin`, the site of the frame that goes there. Answers whether it opened.
    @discardableResult
    func openApp(from embedder: any Page, id: Int, url: String, origin: String) async -> Bool {
        let scheme = URLComponents(string: url)?.scheme?.lowercased() ?? ""
        guard SitePermission.opensOut(scheme) else { return false }
        let app = opening.app(for: url)
        guard !app.isEmpty else { return false }
        let about: [JSONName: JSONValue] = ["app": .string(app), "url": .string(url)]
        guard await ask(embedder, id: id, origin: origin, permissions: ["open:\(scheme)"], about: about) else {
            return false
        }
        do {
            try await opening.open(app: url)
            return true
        } catch {
            return false
        }
    }

    // What a site shows only once it was allowed notifications, its title and body whole: whether it was told the
    // mod's page. A site tells whatever it tells, so one whose title or body is no string, or whose `silent` is no
    // boolean, is dropped.
    private func notified(_ tab: WebTab, origin: String, notification: Int, _ body: [String: Any]) -> Bool {
        guard let title = body["title"] as? String, let text = body["body"] as? String,
            let silent = body["silent"] as? NSNumber, CFGetTypeID(silent) == CFBooleanGetTypeID(),
            let page = tab.embedder,
            permits(WebSession(mod: tab.mod, name: tab.session), origin: origin, name: "notifications")
        else {
            return false
        }
        let told: [JSONName: JSONValue] = [
            "id": .number(Double(tab.id)),
            "notification": .number(Double(notification)),
            "title": .string(title),
            "body": .string(text),
            "silent": .bool(silent.boolValue)
        ]
        passage.tell(page, on: Web.notified, .object(told))

        return true
    }

    // The clipboard's text a site in the web page reads, once it may have `clipboard-read`, or nil where not.
    private func readClipboard(_ tab: WebTab, origin: String) async -> String? {
        guard let page = tab.embedder,
            await request(from: page, id: tab.id, origin: origin, permissions: ["clipboard-read"])
        else {
            return nil
        }
        return clipboard.readText()
    }

    // Whether a site in the web page replaced the clipboard's text with `text`, as it may with `clipboard-write`. A
    // site tells whatever it tells, so `text` that is no string writes nothing.
    private func writeClipboard(_ tab: WebTab, origin: String, _ text: String?) async -> Bool {
        guard let text, let page = tab.embedder,
            await request(from: page, id: tab.id, origin: origin, permissions: ["clipboard-write"])
        else {
            return false
        }
        clipboard.writeText(text)

        return true
    }

    private func report(_ tab: WebTab) {
        guard let page = tab.embedder, tabs[tab.id] === tab else { return }
        aparts[tab.id]?.retitled(WebLabel.of(title: tab.view.title ?? "", url: tab.view.url?.absoluteString ?? ""))
        passage.tell(page, on: Web.changed, .object(["id": .number(Double(tab.id)), "state": tab.state]))
    }

    private func close(_ tab: WebTab) {
        guard tabs.removeValue(forKey: tab.id) != nil else { return }
        handed.remove(tab.id)
        places[tab.id] = nil
        unhold(tab)
        tab.close()
        dialogs?.ended(tab)
        for (id, question) in questions where question.tab == tab.id { settle(id, false) }
        for key in refused.keys {
            refused[key]?[tab.id] = nil
            if refused[key]?.isEmpty == true { refused[key] = nil }
        }
        downloads.closed(tab.id)
        if let page = tab.embedder { passage.tell(page, on: Web.closed, .object(["id": .number(Double(tab.id))])) }
        aparts.removeValue(forKey: tab.id)?.closed()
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
        let session = try session(of: page, payload)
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
            keys.append(Self.key(session, origin, permission))
        }
        keys.forEach(apply)
    }

    // The session `name` of the mod in `page`.
    private func session(of page: any Page, _ name: String) throws -> WebSession {
        let mod = try identity.mod(from: page).id
        guard name.wholeMatch(of: Self.sessionName) != nil else {
            throw CallError("\"\(name)\" is no session's name", kind: "INVALID_ARGUMENT", stage: "call")
        }

        return WebSession(mod: mod, name: name)
    }

    private func session(of page: any Page, _ payload: [JSONName: JSONValue]) throws -> WebSession {
        try session(of: page, Self.text(payload["name"]))
    }

    // One store a session, its pages' and its fetches': a store let go loses what was written in it meanwhile. The
    // cookies its sites set to last the session last `cookieLifetime`.
    private func store(of session: WebSession) -> WKWebsiteDataStore {
        if let store = stores[session] { return store }
        let store = WKWebsiteDataStore(
            forIdentifier: ModPage.store(key: key, name: "persist:\(id):\(session.mod):\(session.name)")
        )
        stores[session] = store
        keepers[session] = CookieKeeper(store: store.httpCookieStore, lifetime: Self.cookieLifetime)

        return store
    }

    // Everything the session's store holds, taken.
    private func clear(_ session: WebSession) async {
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        await store(of: session).removeData(ofTypes: types, modifiedSince: .distantPast)
    }

    // The names of the sessions the mod `mod` used.
    private func used(by mod: String) -> [String] {
        guard case let .object(mods) = keeping.read(Self.sessions), case let .array(names) = mods[JSONName(mod)] else {
            return []
        }
        return names.compactMap { name in
            if case let .string(name) = name { return name }
            return nil
        }
    }

    // A session named is one the mod used, kept so its data goes with the mod.
    private func use(_ session: WebSession) {
        guard !used(by: session.mod).contains(session.name) else { return }
        var mods: [JSONName: JSONValue] = [:]
        if case let .object(kept) = keeping.read(Self.sessions) { mods = kept }
        mods[JSONName(session.mod)] = .array((used(by: session.mod) + [session.name]).map(JSONValue.string))
        keeping.write(Self.sessions, .object(mods))
    }

    // Certificates the mod in `page` trusts in one of its sessions, each `{ host, fingerprint }`: none is trusted where
    // one is not of that shape. What was refused under one now trusted is loaded again.
    private func trust(from page: any Page, _ payload: [JSONName: JSONValue]) throws {
        let session = try session(of: page, payload)
        guard case let .array(entries) = payload["entries"] else { throw Self.invalid("trust", "entries is no array") }
        var keys: [String] = []
        for (index, entry) in entries.enumerated() {
            guard case let .object(fields) = entry, case let .string(host) = fields["host"],
                case let .string(fingerprint) = fields["fingerprint"]
            else {
                throw Self.invalid("trust", "entries[\(index)] is { host, fingerprint }, each a string")
            }
            keys.append(Self.key(session, host, fingerprint))
        }
        for key in keys {
            trusted.insert(key)
            for (id, url) in refused.removeValue(forKey: key) ?? [:] {
                guard let tab = tabs[id] else { continue }
                // A page that never got past the refusal has nothing to reload.
                if tab.isBlank, let url = URL(string: url) { tab.load(url) } else { tab.view.reload() }
            }
        }
    }

    // A certificate the system cannot verify, let through where the mod trusts it in the web page's session, or else
    // refused and the mod's page showing it told.
    private func trusts(_ tab: WebTab, _ certificate: [JSONName: JSONValue]) -> Bool {
        let session = WebSession(mod: tab.mod, name: tab.session)
        let key = Self.key(session, Self.text(certificate["host"]), Self.text(certificate["fingerprint"]))
        if trusted.contains(key) { return true }
        refused[key, default: [:]][tab.id] = Self.text(certificate["url"])
        if let page = tab.embedder {
            let told: JSONValue = .object(["id": .number(Double(tab.id)), "certificate": .object(certificate)])
            passage.tell(page, on: Web.refused, told)
        }

        return false
    }

    // One question per web page, site and set of permissions: a page asking again before it is answered joins the
    // question already up. Only a mod holding system.site-permissions is asked; for any other the site is refused.
    // A question whose web page closes is refused.
    // `about` is told with the question.
    private func ask(
        _ embedder: any Page,
        id: Int,
        origin: String,
        permissions: [String],
        about: [JSONName: JSONValue] = [:]
    ) async -> Bool {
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
            let question: [JSONName: JSONValue] = [
                "id": .number(Double(id)),
                "ask": .number(Double(asks)),
                "origin": .string(origin),
                "permissions": .array(permissions.map(JSONValue.string))
            ]
            passage.tell(embedder, on: Web.asking, .object(question.merging(about) { asked, _ in asked }))
        }
    }

    private func settle(_ id: Int, _ allowed: Bool) {
        guard let question = questions.removeValue(forKey: id) else { return }
        questionFor[question.key] = nil
        for waiting in question.waiting { waiting.resume(returning: allowed) }
    }

    // A mod's id and a session's name hold no `|`.
    private static func key(_ session: WebSession, _ first: String, _ second: String) -> String {
        "\(session.mod)|\(session.name)|\(first)|\(second)"
    }

    private static func invalid(_ member: String, _ problem: String) -> CallError {
        CallError("web.session.\(member): \(problem)", kind: "INVALID_ARGUMENT", stage: "call")
    }

    // The frame `frame` gives in points from the top left of `view`, in `view`'s own points.
    private static func rect(_ frame: [JSONName: JSONValue], in view: NSView?) -> NSRect {
        let number = { (name: JSONName) -> Double in
            if case let .number(value)? = frame[name] { return value }
            return 0
        }
        let height = number("height")
        let top = number("y")
        let y = if let view, !view.isFlipped { view.bounds.height - top - height } else { top }

        return NSRect(x: number("x"), y: y, width: number("width"), height: height)
    }

    private static func text(_ value: JSONValue?) -> String {
        if case let .string(text) = value { return text }
        return ""
    }
}

// The web pages a mod's page shows in itself, as deckit-electron/web/renderer.js asks for them: `web-show`
// `{ partition, url }` answers the id of a web page of the mod's session `partition` spells, loaded at `url`, laid in
// the mod's page and hidden until `web-place` `{ id, frame, visible, surface }` places it, by the frame of its element
// in the page, or in its surface named `surface`, and `{ page }` answers `page`, a window handed to the mod's page,
// laid in it the same way, once. `web-focus` and `web-unfocus` `{ id }` hand it the keyboard and take it back, and
// `web-remove` `{ id }` closes it. The page is told `web-told` `{ id, event }` as the web page takes the keyboard
// (`focus`), is pressed in (`press`), or closes itself (`close`).
extension WebPages: PageEnvironment {
    // The mod's page `page` shows its web pages through the web engine.
    public func embed(_ page: ModPage) {
        page.environment = self
    }

    public func page(_ page: ModPage, told body: JSONValue, on carrier: String) {
        guard case let .object(payload) = body, let tab = guest(of: page, payload) else { return }
        switch carrier {
        case "web-place":
            guard case let .object(frame) = payload["frame"] else { return }
            let number = { (name: JSONName) -> Double in
                if case let .number(value)? = frame[name] { return value }
                return 0
            }
            let over: (page: AnyObject, view: NSView)? = if let name = payload["surface"] {
                page.surface(Self.text(name)).map { surface in (surface, surface.view) }
            } else {
                (page, page.view)
            }
            let rect = NSRect(x: number("x"), y: number("y"), width: number("width"), height: number("height"))
            place(tab, over: over, frame: rect, visible: payload["visible"] == .bool(true))

        case "web-focus":
            hand(tab.view)

        case "web-unfocus":
            unhold(tab)
            tab.view.window?.makeFirstResponder(page.view)

        case "web-remove":
            close(tab)

        default:
            break
        }
    }

    // A web page no session of the mod's names, or `page` no window handed to the mod's page, is not shown: null.
    public func page(_ page: ModPage, asked body: JSONValue, on carrier: String) async throws -> JSONValue {
        guard carrier == "web-show" else { throw Unheard(channel: carrier) }
        guard case let .object(payload) = body else { return .null }
        if case let .number(id) = payload["page"] {
            guard let tab = tabs[Int(id)], tab.embedder === page, handed.remove(tab.id) != nil else { return .null }
            lay(tab, in: page)
            return .number(Double(tab.id))
        }
        let spelled = Self.text(payload["partition"]).split(separator: ":", omittingEmptySubsequences: false)
        guard spelled.count == 4, spelled[0] == "persist", spelled[1] == id, spelled[2] == page.mod,
            let tab = try? open(in: page, session: String(spelled[3]), inPage: true)
        else {
            return .null
        }
        lay(tab, in: page)
        let url = Self.text(payload["url"])
        if !Site.isBlank(url), let address = URL(string: url) { tab.load(address) }

        return .number(Double(tab.id))
    }

    // The web page `tab` laid in the mod's page `page`, hidden until it is placed.
    private func lay(_ tab: WebTab, in page: ModPage) {
        page.view.addSubview(tab.view)
        lay(tab)
    }

    // The web page `tab` laid in a page, hidden until it is placed.
    private func lay(_ tab: WebTab) {
        tab.view.isHidden = true
        tab.pressed = { [weak self] tab in self?.press(tab) }
        tab.focused = { [weak self] tab in
            Self.told(tab, "focus")
            self?.hold(tab)
        }
    }

    // A press on the web page `tab`, told to the page it is laid in: a mod's web page as `press`, any other on
    // `pressed`.
    private func press(_ tab: WebTab) {
        if let page = tab.embedder, !(page is ModPage) {
            passage.tell(page, on: Web.pressed, .object(["id": .number(Double(tab.id))]))
        }
        Self.told(tab, "press")
        pressed?(tab)
    }

    // The web page `tab` holds the focus of the document its element is in: as that document's view takes the
    // keyboard back neither pressed nor given it, the web page takes it, as the element with the focus does.
    private func hold(_ tab: WebTab) {
        guard let web = places[tab.id]?.web as? WebPageView else { return }
        holding[ObjectIdentifier(web)] = tab.id
        web.onRegain = { [weak self, weak web] in
            guard let self, let web else { return }
            handOn(web)
        }
    }

    private func unhold(_ tab: WebTab) {
        holding = holding.filter { $0.value != tab.id }
    }

    // The keyboard `web` took back, handed on to the web page whose element holds its document's focus, once
    // `web` is done taking it.
    private func handOn(_ web: WebPageView) {
        guard let id = holding[ObjectIdentifier(web)], let tab = tabs[id], places[id]?.web === web,
            !tab.view.isHidden
        else {
            return
        }
        Task { @MainActor [weak web, weak tab] in
            guard let web, let tab, web.window?.firstResponder === web else { return }
            hand(tab.view)
        }
    }

    // The web page `tab` shown at `frame` in the page `over` its element is in, a mod's page or a surface of it, or
    // hidden where it is not visible or the surface is not open; who hears it told where it shows now.
    private func place(_ tab: WebTab, over: (page: AnyObject, view: NSView)?, frame: NSRect, visible: Bool) {
        if let over, tab.view.superview !== over.view { over.view.addSubview(tab.view) }
        tab.view.frame = frame
        tab.view.isHidden = !visible || over == nil
        places[tab.id] = over.flatMap { over in
            visible ? Place(over: over.page, web: over.view as? WKWebView, frame: frame) : nil
        }
        placed?(tab)
    }

    // `event` to the page web page `page` is laid in, then on up from it while none cancels it, then to `otherwise`.
    private func passUp(_ event: NSEvent, from page: AnyObject, otherwise: @escaping @MainActor (NSEvent) -> Void) {
        guard let tab = page as? WebTab, let place = places[tab.id], let over = place.over, let web = place.web else {
            otherwise(event)
            return
        }
        Task { [weak self] in
            switch await Self.keyDown(event, at: web) {
            case true?:
                return
            case false?:
                if let self {
                    passUp(event, from: over, otherwise: otherwise)
                } else {
                    otherwise(event)
                }
            case nil:
                otherwise(event)
            }
        }
    }

    // A key down at the element with the keyboard in the document of `web`, as its listeners hear one: whether one
    // cancelled it, nil where it could not be dispatched.
    private static func keyDown(_ event: NSEvent, at web: WKWebView) async -> Bool? {
        let flags = event.modifierFlags
        let options: [String: Any] = [
            "code": KeyCode(event.keyCode).name,
            "key": event.charactersIgnoringModifiers ?? "",
            "metaKey": flags.contains(.command),
            "ctrlKey": flags.contains(.control),
            "altKey": flags.contains(.option),
            "shiftKey": flags.contains(.shift),
            "bubbles": true,
            "cancelable": true,
            "composed": true
        ]
        let source = """
            const event = new KeyboardEvent('keydown', options);
            (document.activeElement ?? document).dispatchEvent(event);
            return event.defaultPrevented;
            """
        let cancelled = try? await web.callAsyncJavaScript(
            source,
            arguments: ["options": options],
            in: nil,
            contentWorld: WebTabScript.world
        )

        return cancelled as? Bool
    }

    private struct Place {
        weak var over: AnyObject?
        weak var web: WKWebView?
        let frame: CGRect
    }

    private static func told(_ tab: WebTab, _ event: String) {
        (tab.embedder as? ModPage)?.tell(
            .object(["id": .number(Double(tab.id)), "event": .string(event)]),
            on: "web-told"
        )
    }
}
