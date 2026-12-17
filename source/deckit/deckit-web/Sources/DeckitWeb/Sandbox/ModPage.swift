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
import DeckitSystem

// A mod's page at `deckit://<mod>.mod/`, served from the mod's folder, keeping what the web keeps in the data store
// `store`, every frame of it menuless (Menuless) and every document of it starting with `script` in deckit's world,
// the page's own world seeing none of it. What it tells and asks crosses on the carriers `deck-tell`, `deck-ask` and
// `deck-ask-sync` to its listener, and on any other carrier to its environment. It takes the pointer only inside its
// `inputRegion` while it has one. Its dialogs, and its surfaces', are asked of `dialogs`, and refused where it has
// none. Given a `reader`, every document of its main frame and of its surfaces' starts with it in deckit's world.
// It and its surfaces run at full speed off screen.
@MainActor
public final class ModPage: Page, ReadPage {
    // MARK: - Property
    // How many pages of each data store are open: a store is removed only once none is.
    private static var open: [UUID: Int] = [:]

    public let mod: String
    public let store: UUID
    public var view: NSView { web }
    // The rects that take the pointer, from its top left; nil, all of it.
    public var inputRegion: [CGRect]? {
        get { web.inputRegion }
        set { web.inputRegion = newValue }
    }

    public weak var listener: (any PageListener)?
    public weak var environment: (any PageEnvironment)?
    public weak var dialogs: PageDialogs?
    public var isGone: Bool { closed || navigation.ended }
    public var isClosed: Bool { isGone }
    // Each count a reader seals, as it posts it: `onReader(page, key, count)`, `page` this one or the surface whose
    // view posted it.
    public var onReader: @MainActor (any Page, String, Int) -> Void = { _, _, _ in }
    // Each move of the window the page is in its drag regions ask, as the press follows the pointer: `onMove(view,
    // move)`, `view` the page's or the surface's whose document was pressed.
    public var onMove: @MainActor (NSView, PageMove) -> Void = { _, _ in }
    let web: WebPageView
    private let messages: Messages
    private let navigation = PageNavigation()
    private let ui: PageUI
    private var allowed: [String: (SurfacePage) -> Void] = [:] // a name -> who is told of the surface it opens
    private var target: String? // the name the page's window.open under way targets, as the page tells it
    public private(set) var surfaces: [String: SurfacePage] = [:] // a name -> the surface open by it
    private let reader: String?
    private var closed = false

    // MARK: - Initializer
    public init(mod: String, folder: URL, store: UUID, script: String, reader: String? = nil) {
        self.mod = mod
        self.store = store
        self.reader = reader
        let messages = Messages()
        self.messages = messages
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = WKWebsiteDataStore(forIdentifier: store)
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        configuration.preferences.runOffScreen()
        configuration.setURLSchemeHandler(
            ModScheme(folder: folder) { [messages] body, reply in messages.requested(body, reply: reply) },
            forURLScheme: ModScheme.name
        )
        let content = configuration.userContentController
        let ui = PageUI()
        self.ui = ui
        ui.menuless(content)
        content.addUserScript(
            WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: Messages.world)
        )
        if let reader { content.addUserScript(PageReader.script(reader)) }
        web = WebPageView(frame: .zero, configuration: configuration)
        web.runWhileCovered()
        web.drawNoBackground()
        content.add(
            MessageHandler(messages) { [weak self] view, key, count in
                self?.heard(from: view, key: key, count: count)
            },
            contentWorld: Messages.world,
            name: Messages.handler
        )
        Self.open[store, default: 0] += 1
        messages.told = { [weak self] carrier, body in
            guard let self else { return }
            if carrier == "deck-tell" {
                listener?.page(self, told: body)
            } else if carrier == "opened" {
                target = nil
            } else if carrier == "drag" || carrier == "title-bar", let pressed = pressed(body) {
                if carrier == "drag" { pressed.drags() } else { onMove(pressed, .doubleClick) }
            } else {
                environment?.page(self, told: body, on: carrier)
            }
        }
        web.onMove = { [weak self, unowned web] move in self?.onMove(web, move) }
        messages.asked = { [weak self] carrier, body in
            guard let self else { throw Unheard(channel: carrier) }
            if carrier == "deck-ask" || carrier == "deck-ask-sync" {
                guard let listener else { throw Unheard(channel: carrier) }
                return await listener.page(self, asked: body, sync: carrier == "deck-ask-sync")
            }
            if carrier == "opening" {
                target = nil
                if case let .object(payload) = body, case let .string(name)? = payload["name"] { target = name }
                return .null
            }
            guard let environment else { throw Unheard(channel: carrier) }
            return try await environment.page(self, asked: body, on: carrier)
        }
        navigation.address = address
        web.navigationDelegate = navigation
        web.uiDelegate = ui
        ui.open = { [weak self] configuration, url in self?.surface(configuration, url: url) }
        ui.asking = { [weak self] dialog in
            guard let self else { return nil }
            return await dialogs?.ask(self, dialog)
        }
        navigation.ending = { [weak self] ending in
            guard let self else { return }
            listener?.page(self, ended: ending)
        }
    }

    // MARK: - Lifecycle

    // MARK: - Public
    public var address: URL { URL(string: "\(ModScheme.name)://\(mod).mod/")! }

    public func load() {
        web.load(URLRequest(url: address))
    }

    // The value of `globalThis.deckitReader?.<call>` in the page's main frame, deckit's world; nil once it is closed,
    // where it is null or the evaluation throws.
    public func reader(_ call: String) async -> JSONValue? {
        guard !closed else { return nil }
        return await PageReader.ask(call, of: web)
    }

    // `message` to deckit's world, unless the page is closed.
    public func tell(_ message: JSONValue) {
        tell(message, on: "deck-tell")
    }

    // `message` to deckit's world on the carrier `carrier`, unless the page is closed.
    public func tell(_ message: JSONValue, on carrier: String) {
        guard !closed else { return }
        web.callAsyncJavaScript(
            messages.tellSource(message, on: carrier),
            arguments: [:],
            in: nil,
            in: Messages.world
        ) { _ in }
    }

    // What the page draws now; while a dialog waits, what it drew last, or nothing; nothing once it is closed.
    public func picture() async -> CGImage? {
        guard !closed else { return nil }
        return await ui.picture(of: web)
    }

    // The page stops and runs nothing more, its dialogs refused; once every page of its store is closed, the store may
    // be removed.
    public func close() {
        guard !closed else { return }
        closed = true
        ui.refuse()
        web.stopLoading()
        web.configuration.userContentController.removeAllScriptMessageHandlers()
        web.configuration.userContentController.removeAllUserScripts()
        web.removeFromSuperview()
        for surface in surfaces.values { surface.close() }
        Self.open[store, default: 1] -= 1
        if Self.open[store] == 0 { Self.open[store] = nil }
        listener?.page(self, ended: .destroyed)
        dialogs?.ended(self)
    }

    // The page may open the document `name` beside itself by `window.open('', name)`, one at a time, `opened(surface)`
    // told once it is open; allowed again, `opened` is the one told from then on. WebKit tells no name a window is
    // opened by: the page tells it on `opening` `{ name }` before its window.open and `opened` after; a window of any
    // other name, or of an address, is no window.
    public func allowSurface(_ name: String, opened: @escaping (SurfacePage) -> Void) {
        allowed[name] = opened
    }

    // The surface the page has open by `name`, or nil.
    public func surface(_ name: String) -> SurfacePage? {
        surfaces[name]
    }

    // The paths of the files dropped on the page last.
    public var droppedFiles: [String] { web.droppedFiles.map(\.path) }

    // The files at `paths` dragged in from outside the app and dropped at `point`, from the page's top left, as
    // WebKit takes a drop.
    public func drop(_ paths: [String], at point: CGPoint) async throws {
        try await web.sendDrop(paths.map { URL(fileURLWithPath: $0) }, at: point)
    }

    // `event` put into the page for a seat, `source` naming its devices (WebPageView.put): each key down made for it
    // is handed to `putting` before the page has it.
    public func put(_ event: Put, source: String, putting: (NSEvent) -> Void) throws {
        try web.put(event, source: source) { made in
            if made.type == .keyDown { putting(made) }
            return false
        }
    }

    // What the app's menu does for `event`, a key down put for a seat that nothing took, in this page alone: the text
    // a copy or a cut takes is handed to `copied` (WebPageView.edit).
    public func edit(_ event: NSEvent, copied: @escaping @MainActor (String) -> Void) {
        web.edit(event, copied: copied)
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
    // a moment after every page of it is closed and let go. WebKit's removal crashes in a process that has made no
    // data store yet, so one is made first.
    public static func remove(store: UUID) async throws {
        if open[store] != nil { throw StoreInUse(store: store) }
        _ = WKWebsiteDataStore(forIdentifier: store)
        try await WKWebsiteDataStore.remove(forIdentifier: store)
    }

    // MARK: - Private
    // The view a drag region's press, told `body`, went down in: the page's, or that of its surface `surface` names.
    private func pressed(_ body: JSONValue) -> WebPageView? {
        guard case let .object(payload) = body, case let .string(name)? = payload["surface"] else { return web }
        return surfaces[name]?.web
    }

    private func surface(_ configuration: WKWebViewConfiguration, url: URL?) -> WKWebView? {
        let name = target
        target = nil
        guard !closed, [nil, "", "about:blank"].contains(url?.absoluteString), let name, surfaces[name] == nil,
            let opened = allowed[name]
        else { return nil }
        let surface = SurfacePage(name: name, configuration: configuration, reader: reader) {
            [weak self] view, key, count in self?.heard(from: view, key: key, count: count)
        }
        surface.dialogs = dialogs
        surface.web.onMove = { [weak self, unowned web = surface.web] move in self?.onMove(web, move) }
        surfaces[name] = surface
        surface.onClose = { [weak self, weak surface] in
            if let self, self.surfaces[name] === surface { self.surfaces[name] = nil }
        }
        opened(surface)

        return surface.web
    }

    private func heard(from view: WKWebView?, key: String, count: Int) {
        let page: (any Page)? = view === web ? self : surfaces.values.first { $0.web === view }
        if let page { onReader(page, key, count) }
    }
}
