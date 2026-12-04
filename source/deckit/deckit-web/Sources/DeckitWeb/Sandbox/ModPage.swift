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
// `inputRegion` while it has one.
@MainActor
public final class ModPage: Page {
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
    public var isGone: Bool { closed || navigation.ended }
    let web: WebPageView
    private let messages: Messages
    private let navigation = PageNavigation()
    private let opening = PageOpening()
    private var allowed: [String: (SurfacePage) -> Void] = [:] // a name -> who is told of the surface it opens
    private var target: String? // the name the page's window.open under way targets, as the page tells it
    private var surfaces: [String: SurfacePage] = [:] // a name -> the surface open by it
    private var closed = false

    // MARK: - Initializer
    public init(mod: String, folder: URL, store: UUID, script: String) {
        self.mod = mod
        self.store = store
        let messages = Messages()
        self.messages = messages
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = WKWebsiteDataStore(forIdentifier: store)
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        configuration.setURLSchemeHandler(
            ModScheme(folder: folder) { [messages] body, reply in messages.requested(body, reply: reply) },
            forURLScheme: ModScheme.name
        )
        let content = configuration.userContentController
        for world in [WKContentWorld.page, Messages.world] {
            content.addUserScript(WKUserScript(
                source: Menuless.script(posting: nil),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: false,
                in: world
            ))
        }
        content.addUserScript(
            WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: Messages.world)
        )
        content.add(MessageHandler(messages), contentWorld: Messages.world, name: Messages.handler)
        web = WebPageView(frame: .zero, configuration: configuration)
        Self.open[store, default: 0] += 1
        messages.told = { [weak self] carrier, body in
            guard let self else { return }
            if carrier == "deck-tell" {
                listener?.page(self, told: body)
            } else if carrier == "opened" {
                target = nil
            } else {
                environment?.page(self, told: body, on: carrier)
            }
        }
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
        web.navigationDelegate = navigation
        web.uiDelegate = opening
        opening.open = { [weak self] configuration, url in self?.surface(configuration, url: url) }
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

    // The page stops and runs nothing more; once every page of its store is closed, the store may be removed.
    public func close() {
        guard !closed else { return }
        closed = true
        web.stopLoading()
        web.configuration.userContentController.removeAllScriptMessageHandlers()
        web.configuration.userContentController.removeAllUserScripts()
        web.removeFromSuperview()
        for surface in surfaces.values { surface.close() }
        Self.open[store, default: 1] -= 1
        if Self.open[store] == 0 { Self.open[store] = nil }
        listener?.page(self, ended: .destroyed)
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
    // a moment after every page of it is closed and let go.
    public static func remove(store: UUID) async throws {
        if open[store] != nil { throw StoreInUse(store: store) }
        try await WKWebsiteDataStore.remove(forIdentifier: store)
    }

    // MARK: - Private
    private func surface(_ configuration: WKWebViewConfiguration, url: URL?) -> WKWebView? {
        let name = target
        target = nil
        guard !closed, [nil, "", "about:blank"].contains(url?.absoluteString), let name, surfaces[name] == nil,
            let opened = allowed[name]
        else { return nil }
        let surface = SurfacePage(name: name, configuration: configuration)
        surfaces[name] = surface
        surface.onClose = { [weak self, weak surface] in
            if let self, self.surfaces[name] === surface { self.surfaces[name] = nil }
        }
        opened(surface)

        return surface.web
    }
}

// What a mod's page asks to open, handed to `open(configuration, url)`: the view it opens, or nil for none.
@MainActor
private final class PageOpening: NSObject, WKUIDelegate {
    var open: (WKWebViewConfiguration, URL?) -> WKWebView? = { _, _ in nil }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        open(configuration, navigationAction.request.url)
    }
}

// What a mod's page tells and asks on a carrier that is not deckit's own: what the app around the page hears.
@MainActor
public protocol PageEnvironment: AnyObject {
    func page(_ page: ModPage, told body: JSONValue, on carrier: String)
    func page(_ page: ModPage, asked body: JSONValue, on carrier: String) async throws -> JSONValue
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
