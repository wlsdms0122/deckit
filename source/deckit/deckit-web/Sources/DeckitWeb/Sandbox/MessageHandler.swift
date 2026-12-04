//
//  MessageHandler.swift
//  DeckitWeb
//
//  Created by JSilver on 12/5/26.
//

import WebKit

// What deckit's world of a page or of its surface posts: the reader's word to `heard`, with the view that posted it,
// any other post to `messages`. WebKit holds its handler, which holds the messages, which hold the page only weakly,
// so a page is let go with its view.
@MainActor
final class MessageHandler: NSObject, WKScriptMessageHandler {
    private let messages: Messages?
    private let heard: @MainActor (WKWebView?, String, Int) -> Void

    init(_ messages: Messages?, heard: @escaping @MainActor (WKWebView?, String, Int) -> Void) {
        self.messages = messages
        self.heard = heard
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let text = message.body as? String else { return }
        guard PageReader.isWord(text) else {
            messages?.posted(text)
            return
        }
        guard let word = PageReader.heard(text) else { return }
        heard(message.webView, word.key, word.count)
    }
}
