//
//  WebTab.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import WebKit
import Deck
import DeckitSystem

// A web page a mod's page shows, in the page (`inPage`) or apart, keeping what the web keeps in the data store `store`.
// Each load is asked of `loading` first, a link the page follows too; each change is told by `changed`. A load that
// fails before anything of it is committed is held as the page's failure until a load commits. What it cannot show,
// what the server says is a file to keep, and a link to download are handed `downloading`.
@MainActor
final class WebTab: NSObject {
    // MARK: - Property
    let id: Int
    let mod: String
    let session: String
    let inPage: Bool
    weak var embedder: (any Page)?
    let view: WKWebView
    // What becomes of a load of `to` from `from`, `followed` for a link the page follows.
    var loading: (WebTab, _ to: URL, _ from: URL?, _ followed: Bool) -> LoadVerdict = { _, _, _, _ in .refuse }
    var changed: (WebTab) -> Void = { _ in }
    // Whether a site of `origin` in the page may have `permissions`, by the names the web platform gives each.
    var requesting: (WebTab, _ origin: String, _ permissions: [String]) async -> Bool = { _, _, _ in false }
    var downloading: (WebTab, WKDownload) -> Void = { _, download in download.cancel { _ in } }
    private var failure: LoadFailure?
    private var provisional = false
    // The address the main frame's load under way asked for.
    private var requested: URL?
    private var observations: [NSKeyValueObservation] = []

    // MARK: - Initializer
    init(id: Int, mod: String, session: String, inPage: Bool, embedder: any Page, store: UUID) {
        self.id = id
        self.mod = mod
        self.session = session
        self.inPage = inPage
        self.embedder = embedder
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = WKWebsiteDataStore(forIdentifier: store)
        view = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        view.navigationDelegate = self
        view.uiDelegate = self
        let told: @Sendable (WKWebView, Any) -> Void = { [weak self] _, _ in
            MainActor.assumeIsolated { self.map { tab in tab.changed(tab) } }
        }
        observations = [
            view.observe(\.url) { view, change in told(view, change) },
            view.observe(\.title) { view, change in told(view, change) },
            view.observe(\.isLoading) { view, change in told(view, change) },
            view.observe(\.canGoBack) { view, change in told(view, change) },
            view.observe(\.canGoForward) { view, change in told(view, change) }
        ]
    }

    // MARK: - Public
    var isBlank: Bool {
        guard let url = view.url else { return true }
        return Site.isBlank(url.absoluteString)
    }

    var state: JSONValue {
        .object([
            "url": .string(view.url?.absoluteString ?? ""),
            "title": .string(view.title ?? ""),
            "loading": .bool(view.isLoading),
            "canGoBack": .bool(view.canGoBack || (failure != nil && !isBlank)),
            "canGoForward": .bool(view.canGoForward),
            "blank": .bool(isBlank),
            "failure": failure?.value ?? .null
        ])
    }

    // A file is read from its folder.
    func load(_ url: URL) {
        guard loading(self, url, view.url, false) == .load else { return }
        if url.isFileURL {
            view.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        } else {
            view.load(URLRequest(url: url))
        }
    }

    // What a page that failed to load still shows is behind its failure, and its history holds only what committed: a
    // page held at a failure goes back to what it showed, and reloads the address that failed.
    func navigate(_ to: String) {
        if failure != nil, to == "back", !isBlank {
            failure = nil
            return changed(self)
        }
        if let failure, to == "reload", let url = URL(string: failure.url) { return load(url) }
        switch to {
        case "back" where view.canGoBack: view.goBack()
        case "forward" where view.canGoForward: view.goForward()
        case "reload": view.reload()
        case "stop": view.stopLoading()
        default: break
        }
    }

    func close() {
        observations = []
        view.stopLoading()
        view.navigationDelegate = nil
        view.uiDelegate = nil
    }
}

extension WebTab: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView,
        decidePolicyFor action: WKNavigationAction,
        decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
    ) {
        if action.shouldPerformDownload { return decisionHandler(.download) }
        guard action.targetFrame?.isMainFrame == true, let url = action.request.url else {
            return decisionHandler(.allow)
        }
        let allowed = loading(self, url, webView.url, true) == .load
        if allowed { requested = url }
        decisionHandler(allowed ? .allow : .cancel)
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor response: WKNavigationResponse,
        decisionHandler: @escaping @MainActor (WKNavigationResponsePolicy) -> Void
    ) {
        let disposition = (response.response as? HTTPURLResponse)?
            .value(forHTTPHeaderField: "Content-Disposition")?
            .trimmingCharacters(in: .whitespaces)
            .lowercased()
        let attachment = disposition?.hasPrefix("attachment") ?? false
        decisionHandler(attachment || !response.canShowMIMEType ? .download : .allow)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        downloading(self, download)
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        downloading(self, download)
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        provisional = true
        changed(self)
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        provisional = false
        failure = nil
        changed(self)
    }

    // Only the URL loading system's codes tell a load that failed; WebKit's own, a load its policy stopped, none.
    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: any Error
    ) {
        let error = error as NSError
        let kind = error.domain == NSURLErrorDomain ? LoadFailure.kind(of: error.code) : nil
        if provisional, let kind {
            let url = error.userInfo[NSURLErrorFailingURLErrorKey] as? URL ?? requested
            failure = LoadFailure(url: url?.absoluteString ?? "", kind: kind)
        }
        provisional = false
        changed(self)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
        changed(self)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        changed(self)
    }
}

extension WebTab: WKUIDelegate {
    // The camera and the microphone a site asks for, asked as the asking frame's site.
    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping @MainActor (WKPermissionDecision) -> Void
    ) {
        let permissions = switch type {
        case .camera: ["camera"]
        case .microphone: ["microphone"]
        case .cameraAndMicrophone: ["camera", "microphone"]
        @unknown default: [String]()
        }
        let port = origin.port == 0 ? "" : ":\(origin.port)"
        let site = Site.origin(of: "\(origin.protocol)://\(origin.host)\(port)")
        Task { @MainActor in
            decisionHandler(await requesting(self, site, permissions) ? .grant : .deny)
        }
    }
}
