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
// each change it tells heard by the page's listeners, until it is closed.
@MainActor
public final class WebPage {
    // MARK: - Property
    public let id: Int
    public let session: String
    public private(set) var state = WebPageState.blankPage
    public private(set) var isClosed = false
    public var onChange: ((WebPageState) -> Void)?
    public var onFound: ((WebFound) -> Void)?
    public var onAsk: ((WebSiteAsk) -> Void)?
    public var onClose: (() -> Void)?
    private let tell: (Channel, [JSONName: JSONValue]) throws -> Void

    // MARK: - Initializer
    init(id: Int, session: String, tell: @escaping (Channel, [JSONName: JSONValue]) throws -> Void) {
        self.id = id
        self.session = session
        self.tell = tell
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

    public func close() throws {
        try send(Channels.WebEngine.close, [:])
    }

    // The page laid at `frame`, in points from the top left of the content of the mod's window `window`, shown
    // where `visible`.
    public func place(window: Int, frame: CGRect, visible: Bool) throws {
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
