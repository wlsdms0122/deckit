//
//  WebTabScriptHandler.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import WebKit

// The script's words, to a web page held weakly, as the content controller holds its handler.
@MainActor
final class WebTabScriptHandler: NSObject, WKScriptMessageHandler {
    // MARK: - Property
    private let heard: @MainActor ([String: Any]) -> Void

    // MARK: - Initializer
    init(heard: @escaping @MainActor ([String: Any]) -> Void) {
        self.heard = heard
    }

    // MARK: - Public
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let body = message.body as? [String: Any] else { return }
        heard(body)
    }
}
