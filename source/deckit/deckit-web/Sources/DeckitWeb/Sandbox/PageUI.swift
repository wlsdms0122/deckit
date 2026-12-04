//
//  PageUI.swift
//  DeckitWeb
//
//  Created by JSilver on 12/5/26.
//

import WebKit
import Deck
import DeckitSystem

// What a mod's page or its surface asks of the app around it: a view to open, handed to `open(configuration, url)`,
// nil for none, and its JavaScript dialogs, each replied what `asking(dialog)` answers, nil the refusal. Those not
// replied yet are refused at once by `refuse()`, and their answers go nowhere. Each press or key Menuless prevents in
// deckit's world asks an alert in place of what it would open, whose answer goes nowhere. A picture of the page is
// what it drew last while a dialog waits, so no picture waits on it.
@MainActor
final class PageUI: NSObject, WKUIDelegate, WKScriptMessageHandler {
    // MARK: - Property
    var open: (WKWebViewConfiguration, URL?) -> WKWebView? = { _, _ in nil }
    var asking: (PageDialog) async -> JSONValue? = { _ in nil }
    private var waiting: [Int: (JSONValue?) -> Void] = [:]
    private var sequence = 0
    private var drawnLast: CGImage?

    // MARK: - Public
    // What `web` draws now; while a dialog waits, what it drew last, taking no new picture, or nothing.
    func picture(of web: WKWebView) async -> CGImage? {
        guard waiting.isEmpty else { return drawnLast }
        let picture = await withCheckedContinuation { (done: CheckedContinuation<CGImage?, Never>) in
            web.takeSnapshot(with: nil) { image, _ in
                done.resume(returning: image?.cgImage(forProposedRect: nil, context: nil, hints: nil))
            }
        }
        if let picture { drawnLast = picture }
        return picture
    }

    // Every frame of what `content` runs starts menuless (Menuless) in both worlds, deckit's posting to this.
    func menuless(_ content: WKUserContentController) {
        for world in [WKContentWorld.page, Messages.world] {
            content.addUserScript(WKUserScript(
                source: Menuless.script(posting: world == Messages.world ? Menuless.handler : nil),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: false,
                in: world
            ))
        }
        content.add(self, contentWorld: Messages.world, name: Menuless.handler)
    }

    func refuse() {
        let replies = waiting.values
        waiting = [:]
        for reply in replies { reply(nil) }
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        open(configuration, navigationAction.request.url)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor () -> Void
    ) {
        ask("alert", message, frame: frame) { _ in completionHandler() }
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor (Bool) -> Void
    ) {
        ask("confirm", message, frame: frame) { reply in completionHandler(reply == .bool(true)) }
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor (String?) -> Void
    ) {
        ask("prompt", prompt, value: defaultText ?? "", frame: frame) { reply in
            guard case let .string(text) = reply else { return completionHandler(nil) }
            completionHandler(text)
        }
    }

    // WebKit's own hook, which it asks on a navigation of the page whose document asks to be let go. Its text is the
    // engine's, never the page's, so the message is empty; refused, the page leaves.
    @objc(_webView:runBeforeUnloadConfirmPanelWithMessage:initiatedByFrame:completionHandler:)
    func webView(
        _ webView: WKWebView,
        runBeforeUnloadConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor (Bool) -> Void
    ) {
        ask("leave", "", frame: frame) { reply in completionHandler(reply != .bool(false)) }
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        ask("alert", Menuless.unsupported, frame: message.frameInfo) { _ in }
    }

    // MARK: - Private
    // A JavaScript dialog of `kind` the frame `frame` asks, its reply handed `reply` once, answered or refused.
    private func ask(
        _ kind: String,
        _ message: String,
        value: String = "",
        frame: WKFrameInfo,
        reply: @escaping @MainActor (JSONValue?) -> Void
    ) {
        let origin = frame.securityOrigin
        let port = origin.port == 0 ? "" : ":\(origin.port)"
        let dialog = PageDialog(
            kind: kind,
            message: message,
            value: value,
            origin: Site.origin(of: "\(origin.protocol)://\(origin.host)\(port)")
        )
        sequence += 1
        let key = sequence
        waiting[key] = reply
        Task { @MainActor [weak self] in
            let answer = await self?.asking(dialog)
            self?.waiting.removeValue(forKey: key)?(answer)
        }
    }
}
