//
//  WebPage.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import Foundation
import Deck
import DeckitWire

// A web page the shell holds for the mod, under the id it answered: each call a tell on the shell's web channel,
// each change it tells heard by the page's listeners, until it is closed. What it asks of the mod is answered as the
// web side answers it where nothing answers: a link out and a download go ahead, a window opened goes elsewhere.
@MainActor
public final class WebPage {
    // MARK: - Property
    public let id: Int
    public let session: String
    public private(set) var state = WebPageState.blankPage
    public private(set) var isClosed = false
    // The mod's window it was last laid in.
    public private(set) var window: Int?
    public var onChange: ((WebPageState) -> Void)?
    public var onFound: ((WebFound) -> Void)?
    public var onAsk: ((WebSiteAsk) -> Void)?
    public var onClose: (() -> Void)?
    public var onCertificateRefused: ((WebCertificate) -> Void)?
    public var onNotification: ((WebNotification) -> Void)?
    // Whether a file page's link to the web opens elsewhere; only false keeps it in.
    public var shouldLeave: (@MainActor (String) async -> Bool)?
    // Whether the page a window opened is taken as one of the mod's; one not taken closes, and its address opens
    // elsewhere but for a blank one.
    public var openWindow: (@MainActor (WebPage, WebOpening) async -> Bool)?
    // Whether a download the page started is saved; only false refuses it.
    public var shouldDownload: (@MainActor (WebDownloadAsk) async -> Bool)?
    private let tell: (Channel, [JSONName: JSONValue]) throws -> Void
    private let elsewhere: @MainActor (String, Bool) async throws -> Void

    // MARK: - Initializer
    init(
        id: Int,
        session: String,
        tell: @escaping (Channel, [JSONName: JSONValue]) throws -> Void,
        elsewhere: @escaping @MainActor (String, Bool) async throws -> Void = { _, _ in }
    ) {
        self.id = id
        self.session = session
        self.tell = tell
        self.elsewhere = elsewhere
    }

    // MARK: - Lifecycle
    func changed(_ told: JSONValue?) {
        state = WebPageState(told)
        onChange?(state)
    }

    func found(_ members: [JSONName: JSONValue]) {
        guard let found = WebFound(members) else { return }
        onFound?(found)
    }

    func asked(_ members: [JSONName: JSONValue]) {
        guard let ask = WebSiteAsk(members) else { return }
        onAsk?(ask)
    }

    func refused(_ certificate: JSONValue?) {
        guard let certificate = WebCertificate(certificate) else { return }
        onCertificateRefused?(certificate)
    }

    func notified(_ members: [JSONName: JSONValue]) {
        guard let notification = WebNotification(members) else { return }
        onNotification?(notification)
    }

    // `{ url }`, the web a file page's link leads to.
    func leaving(_ members: [JSONName: JSONValue]) async {
        guard case let .string(url)? = members["url"] else { return }
        if let shouldLeave, await shouldLeave(url) == false { return }
        try? await elsewhere(url, true)
    }

    // `opened`, the page the shell made for `opening`, if it made one.
    func opening(_ opened: WebPage?, _ opening: WebOpening) async {
        if let opened {
            if let openWindow, await openWindow(opened, opening) { return }
            try? opened.close()
        }
        guard !opening.isBlank else { return }
        try? await elsewhere(opening.url, opening.activates)
    }

    func saving(_ members: [JSONName: JSONValue]) async {
        guard let ask = WebDownloadAsk(members) else { return }
        var save = true
        if let shouldDownload { save = await shouldDownload(ask) }
        try? send(Channels.WebEngine.save, ["ask": .number(Double(ask.id)), "save": .bool(save)])
    }

    func closed() {
        guard !isClosed else { return }
        isClosed = true
        onClose?()
    }

    // MARK: - Public
    public func load(_ url: String) throws {
        try send(Channels.WebEngine.load, ["url": .string(url)])
    }

    public func back() throws {
        try navigate("back")
    }

    public func forward() throws {
        try navigate("forward")
    }

    public func reload() throws {
        try navigate("reload")
    }

    public func stop() throws {
        try navigate("stop")
    }

    public func mute(_ on: Bool) throws {
        try send(Channels.WebEngine.mute, ["on": .bool(on)])
    }

    // `text` found from the start, or the next or previous match of a find going on.
    public func find(_ text: String, start: Bool, back: Bool = false, matchCase: Bool = false) throws {
        try send(
            Channels.WebEngine.find,
            ["text": .string(text), "start": .bool(start), "back": .bool(back), "matchCase": .bool(matchCase)]
        )
    }

    public func stopFind(keepSelection: Bool = false) throws {
        try send(Channels.WebEngine.stopFind, ["keepSelection": .bool(keepSelection)])
    }

    // The shell told to tell the page's state again.
    public func refresh() throws {
        try send(Channels.WebEngine.state, [:])
    }

    // The site's question `ask` answered.
    public func permit(_ ask: WebSiteAsk, allow: Bool) throws {
        try send(Channels.WebEngine.permit, ["ask": .number(Double(ask.id)), "allow": .bool(allow)])
    }

    // The page's notification `notification` pressed.
    public func click(_ notification: WebNotification) throws {
        try send(Channels.WebEngine.clickNotification, ["notification": .number(Double(notification.id))])
    }

    public func close() throws {
        try send(Channels.WebEngine.close, [:])
    }

    // The page laid at `frame`, in points from the top left of the content of the mod's window `window`, shown
    // where `visible`.
    public func place(window: Int, frame: CGRect, visible: Bool) throws {
        self.window = window
        let rect: JSONValue = .object([
            "x": .number(Double(frame.minX)),
            "y": .number(Double(frame.minY)),
            "width": .number(Double(frame.width)),
            "height": .number(Double(frame.height))
        ])
        try send(
            Channels.WebEngine.place,
            ["window": .number(Double(window)), "frame": rect, "visible": .bool(visible)]
        )
    }

    // The keyboard handed to the page laid in a window, or taken back from it.
    public func focus(_ on: Bool) throws {
        try send(Channels.WebEngine.focus, ["on": .bool(on)])
    }

    public func zoom(_ factor: Double) throws {
        try send(Channels.WebEngine.zoom, ["factor": .number(factor)])
    }

    // MARK: - Private
    private func navigate(_ to: String) throws {
        try send(Channels.WebEngine.navigate, ["to": .string(to)])
    }

    private func send(_ channel: Channel, _ body: [JSONName: JSONValue]) throws {
        guard !isClosed else { throw DeckitError.call("ENDED", "web page \(id) is closed") }
        try tell(channel, body.merging(["id": .number(Double(id))]) { given, _ in given })
    }
}
