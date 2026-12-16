//
//  PageNavigation.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import WebKit
import DeckitSystem

// How a page's documents end, as WebKit tells its navigations: a document committed over one that ran is replaced,
// one whose process ended is gone until the next commits, and a load that fails did not load. The main frame loads
// `address` alone, its fragment aside: a navigation the page makes elsewhere is refused.
@MainActor
final class PageNavigation: NSObject, WKNavigationDelegate {
    // MARK: - Property
    var ending: (PageEnding) -> Void = { _ in }
    var address: URL?
    private(set) var ended = false
    private var running = false

    // MARK: - Initializer
    // MARK: - Lifecycle
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
    ) {
        guard navigationAction.targetFrame?.isMainFrame == true, let address else {
            decisionHandler(.allow)
            return
        }
        let url = navigationAction.request.url.flatMap(Self.withoutFragment)
        decisionHandler(url == Self.withoutFragment(address) ? .allow : .cancel)
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        let replaced = running
        running = true
        ended = false
        if replaced { ending(.replaced) }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
        ending(.failed(error.localizedDescription))
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: any Error
    ) {
        ending(.failed(error.localizedDescription))
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        running = false
        ended = true
        ending(.gone("its process ended"))
    }

    // MARK: - Public
    // MARK: - Private
    private static func withoutFragment(_ url: URL) -> URL? {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.fragment = nil
        return components?.url
    }
}
