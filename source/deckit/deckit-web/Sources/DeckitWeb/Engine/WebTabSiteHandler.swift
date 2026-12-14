//
//  WebTabSiteHandler.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import WebKit

// The words of the site's script, `site`, as deckit's world relays them, answered as `answer` answers them, to a web
// page held weakly. A frame's word is its own origin's.
@MainActor
final class WebTabSiteHandler: NSObject, WKScriptMessageHandlerWithReply {
    // MARK: - Property
    private let answer: @MainActor (_ origin: String, _ body: [String: Any]) async -> Any?

    // MARK: - Initializer
    init(answer: @escaping @MainActor (_ origin: String, _ body: [String: Any]) async -> Any?) {
        self.answer = answer
    }

    // MARK: - Public
    func userContentController(
        _ controller: WKUserContentController,
        didReceive message: WKScriptMessage,
        replyHandler: @escaping @MainActor @Sendable (Any?, String?) -> Void
    ) {
        guard let body = message.body as? [String: Any] else { return replyHandler(nil, nil) }
        let origin = message.frameInfo.securityOrigin
        let port = origin.port == 0 ? "" : ":\(origin.port)"
        let site = Site.origin(of: "\(origin.protocol)://\(origin.host)\(port)")
        Task { @MainActor in
            replyHandler(await answer(site, body) ?? NSNull(), nil)
        }
    }
}
