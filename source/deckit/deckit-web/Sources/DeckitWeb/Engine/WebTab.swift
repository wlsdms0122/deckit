//
//  WebTab.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import WebKit
import CryptoKit
import Deck
import DeckitSystem

// A web page a mod's page shows, in the page (`inPage`) or apart, keeping what the web keeps in the data store `store`.
// Each load is asked of `loading` first, a link the page follows too; each change is told by `changed`. A load that
// fails before anything of it is committed is held as the page's failure until a load commits. What it cannot show,
// what the server says is a file to keep, and a link to download are handed `downloading`. Its icon and sound are
// told by deckit's script in it (WebTabScript); a search in it is told by `found`. A server whose certificate the
// system cannot verify is let through only where `trusting` says it is trusted. An address of a scheme a page does not
// show is an app's, handed `goingOut`; a window the page opens is what `windowOpen` gives, and one closing itself is
// told by `closing`. Its sites' notifications and clipboard are deckit's script's in their world (WebTabScript.site):
// a notification is shown where `notifying` shows it, `permitting` tells whether a site may have one, `held` what
// sites have as each document starts, and the clipboard is read by `reading` and written by `writing`.
// Given a `reader`, every document of its main frame starts with it in deckit's world.
@MainActor
final class WebTab: NSObject, Page, ReadPage {
    // MARK: - Property
    // What a page goes to itself; any other scheme is an app's.
    private static let shown: Set<String> = ["http", "https", "about", "data", "blob", "file", "javascript"]
    // What WebKit adds to its user agent, as Safari does, the WebKit it shows pages on being Safari's.
    private static let agentName: String = {
        let version = Bundle(path: "/Applications/Safari.app")?
            .object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        return version.map { version in "Version/\(version) Safari/605.1.15" } ?? ""
    }()

    let id: Int
    let mod: String
    let session: String
    let inPage: Bool
    weak var embedder: (any Page)?
    let view: WKWebView
    // The mouse's button pressed in it, and the keyboard taken by it.
    var pressed: (WebTab) -> Void = { _ in }
    var focused: (WebTab) -> Void = { _ in }
    // What becomes of a load of `to` from `from`, `followed` for a link the page follows.
    var loading: (WebTab, _ to: URL, _ from: URL?, _ followed: Bool) -> LoadVerdict = { _, _, _, _ in .refuse }
    var changed: (WebTab) -> Void = { _ in }
    // Whether a site of `origin` in the page may have `permissions`, by the names the web platform gives each.
    var requesting: (WebTab, _ origin: String, _ permissions: [String]) async -> Bool = { _, _, _ in false }
    var downloading: (WebTab, WKDownload) -> Void = { _, download in download.cancel { _ in } }
    var found: (WebTab, _ matches: Int, _ active: Int) -> Void = { _, _, _ in }
    // Whether a certificate is trusted, `{ url, host, error, fingerprint, subject, issuer }`.
    var trusting: (WebTab, _ certificate: [JSONName: JSONValue]) -> Bool = { _, _ in false }
    // An app's address the page goes to, `origin` the site of the frame that goes there.
    var goingOut: (WebTab, _ url: String, _ origin: String) -> Void = { _, _, _ in }
    // The page for a window the page opens at `url`, made with WebKit's `configuration`, or nil for none.
    var windowOpen: (WebTab, _ url: String, _ origin: String, _ activates: Bool, WKWebViewConfiguration) -> WebTab? = {
        _, _, _, _, _ in nil
    }
    var closing: (WebTab) -> Void = { _ in }
    // Whether the notification numbered `notification` a site of `origin` shows, `{ title, body, silent }`, is shown.
    var notifying: (WebTab, _ origin: String, _ notification: Int, _ body: [String: Any]) -> Bool = { _, _, _, _ in
        false
    }
    var permitting: (WebTab, _ origin: String, _ name: String) -> Bool = { _, _, _ in false }
    // For each name a document reads as it starts, true where every site has it, else the origins that have it.
    var held: (WebTab) -> JSONValue = { _ in .object([:]) }
    // The clipboard's text, or nil where the site may not read it.
    var reading: (WebTab, _ origin: String) async -> String? = { _, _ in nil }
    // Whether the site wrote `text`, nil for what is no string, to the clipboard.
    var writing: (WebTab, _ origin: String, _ text: String?) async -> Bool = { _, _, _ in false }
    // The reply to a JavaScript dialog the page asks, or nil for the refusal (MachineDialogs).
    var asking: (WebTab, PageDialog) async -> JSONValue? = { _, _ in nil }
    // As a page that asks dialogs: deckit tells it nothing, and it is gone once closed.
    weak var listener: (any PageListener)?
    private(set) var isGone = false
    private(set) var muted = false
    private var icon = ""
    private var audible = false
    // The match a search is at, from 1, or 0 for none.
    private var active = 0
    private var failure: LoadFailure?
    private var provisional = false
    // The address the main frame's load under way asked for.
    private var requested: URL?
    private var observations: [NSKeyValueObservation] = []
    // The notifications its document showed, by number.
    private var shown: [Int: Shown] = [:]
    private var notifications = 0
    // What the documents of the page start with, as `held` tells it, and the words of documents waiting to be let
    // have notifications.
    private var starting = "{}"
    private let reader: String?
    private var news: [(origin: String, waiting: CheckedContinuation<Bool, Never>)] = []

    // A notification a site showed, and its word waiting for its click.
    private struct Shown {
        let origin: String
        var clicked = false
        var waiting: CheckedContinuation<Bool, Never>?
    }

    // MARK: - Initializer
    // A window's `configuration` is WebKit's copy of its opener's, whose scripts and handlers are the opener's: the
    // page's own are set before the view is made.
    init(
        id: Int,
        mod: String,
        session: String,
        inPage: Bool,
        embedder: any Page,
        store: WKWebsiteDataStore,
        reader: String?,
        configuration: WKWebViewConfiguration = WKWebViewConfiguration()
    ) {
        self.id = id
        self.mod = mod
        self.session = session
        self.inPage = inPage
        self.embedder = embedder
        self.reader = reader
        configuration.websiteDataStore = store
        configuration.userContentController = WKUserContentController()
        // A page opens a window only just after a key or mouse press in it, as a browser blocks a popup otherwise.
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.applicationNameForUserAgent = Self.agentName
        Self.addScripts(to: configuration.userContentController, held: "{}", reader: reader)
        let view = TabView(frame: .zero, configuration: configuration)
        self.view = view
        super.init()
        view.pressed = { [weak self] in self.map { tab in tab.pressed(tab) } }
        view.focused = { [weak self] in self.map { tab in tab.focused(tab) } }
        let handler = WebTabScriptHandler { [weak self] body in self?.heard(body) }
        configuration.userContentController.add(handler, contentWorld: WebTabScript.world, name: WebTabScript.handler)
        let answer = WebTabSiteHandler { [weak self] origin, body in await self?.answer(origin, body) }
        configuration.userContentController.addScriptMessageHandler(
            answer,
            contentWorld: WebTabScript.world,
            name: WebTabScript.siteHandler
        )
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
            view.observe(\.canGoForward) { view, change in told(view, change) },
            view.observe(\.cameraCaptureState) { view, change in told(view, change) },
            view.observe(\.microphoneCaptureState) { view, change in told(view, change) }
        ]
    }

    // MARK: - Public
    var isClosed: Bool { isGone }

    // The value of `globalThis.deckitReader?.<call>` in the page's main frame, deckit's world; nil once it is closed,
    // where it is null or the evaluation throws.
    func reader(_ call: String) async -> JSONValue? {
        guard !isGone else { return nil }
        return await PageReader.ask(call, of: view)
    }

    var isBlank: Bool {
        guard let url = view.url else { return true }
        return Site.isBlank(url.absoluteString)
    }

    var state: JSONValue {
        .object([
            "url": .string(view.url?.absoluteString ?? ""),
            "title": .string(view.title ?? ""),
            "icon": .string(icon),
            "loading": .bool(view.isLoading),
            "canGoBack": .bool(view.canGoBack || (failure != nil && !isBlank)),
            "canGoForward": .bool(view.canGoForward),
            "blank": .bool(isBlank),
            "audible": .bool(audible),
            "muted": .bool(muted),
            "capture": .object([
                "camera": .bool(view.cameraCaptureState == .active),
                "microphone": .bool(view.microphoneCaptureState == .active),
                "screen": .bool(false)
            ]),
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

    func mute(_ on: Bool) {
        muted = on
        run("window.__deckit?.mute(\(on))")
        changed(self)
    }

    // A new search starts at the first match; the next goes on from the last, around the page. WebKit finds and shows
    // a match but does not count them, so deckit's script counts.
    func find(_ text: String, start: Bool, back: Bool, matchCase: Bool) {
        guard !text.isEmpty else { return }
        let configuration = WKFindConfiguration()
        configuration.backwards = back
        configuration.caseSensitive = matchCase
        let quoted = String(decoding: (try? JSONEncoder().encode(text)) ?? Data("\"\"".utf8), as: UTF8.self)
        run("window.__deckit?.count(\(quoted), \(matchCase)) ?? 0") { [self] counted in
            let matches = (counted as? NSNumber)?.intValue ?? 0
            view.find(text, configuration: configuration) { [self] result in
                MainActor.assumeIsolated {
                    // A search from no match going back starts past the first, at the last.
                    let last = start || active == 0 ? (back ? 1 : 0) : active
                    let hit = result.matchFound && matches > 0
                    active = !hit ? 0 : back ? (last - 2 + matches) % matches + 1 : last % matches + 1
                    found(self, result.matchFound ? matches : 0, active)
                }
            }
        }
    }

    func stopFind(keepSelection: Bool) {
        active = 0
        if !keepSelection {
            run("window.__deckit?.unselect()")
        }
    }

    // What a site may have changed: a document waiting to be let have notifications is told once it is.
    func recheck() {
        let ready = news.filter { word in permitting(self, word.origin, "notifications") }
        news.removeAll { word in permitting(self, word.origin, "notifications") }
        for word in ready { word.waiting.resume(returning: true) }
    }

    // The notification numbered `notification` clicked: once, as soon as its site's word waits for it.
    func click(_ notification: Int) {
        guard shown[notification] != nil else { return }
        guard let waiting = shown[notification]?.waiting else {
            shown[notification]?.clicked = true
            return
        }
        shown[notification] = nil
        waiting.resume(returning: true)
    }

    func load() {}

    func tell(_ message: JSONValue) {}

    func close() {
        isGone = true
        forget()
        view.configuration.userContentController.removeAllScriptMessageHandlers()
        observations = []
        view.stopLoading()
        view.navigationDelegate = nil
        view.uiDelegate = nil
        view.removeFromSuperview()
    }

    // MARK: - Private
    // A site's word, of a frame of `origin` (WebTabScript.site).
    private func answer(_ origin: String, _ body: [String: Any]) async -> Any? {
        switch body["op"] as? String {
        case "news":
            if permitting(self, origin, "notifications") { return true }
            return await withCheckedContinuation { waiting in news.append((origin, waiting)) }

        case "show":
            notifications += 1
            guard notifying(self, origin, notifications, body) else { return false }
            shown[notifications] = Shown(origin: origin)
            return notifications

        case "click":
            // Only the site that showed it waits for its click, once.
            guard let number = (body["notification"] as? NSNumber)?.intValue, let notification = shown[number],
                notification.origin == origin, notification.waiting == nil
            else {
                return false
            }
            if notification.clicked {
                shown[number] = nil
                return true
            }
            return await withCheckedContinuation { waiting in shown[number]?.waiting = waiting }

        case "request":
            return await requesting(self, origin, ["notifications"])

        case "display":
            return await requesting(self, origin, ["display-capture"])

        case "read":
            return await reading(self, origin)

        case "write":
            return await writing(self, origin, body["text"] as? String)

        default:
            return nil
        }
    }

    // Deckit's script `source` run in its world in the main frame, giving the page no user activation, which WebKit's
    // public ways to run one give; `answer` takes what it answers, or nothing.
    private func run(_ source: String, answer: @escaping @MainActor (Any?) -> Void = { _ in }) {
        unsafeBitCast(view, to: Gestureless.self)
            .evaluate(source, url: nil, frame: nil, world: WebTabScript.world, gesture: false) { value, _ in
                nonisolated(unsafe) let value = value
                MainActor.assumeIsolated { answer(value) }
            }
    }

    // The notifications shown, and the words waiting, go with the document of them.
    private func forget() {
        let waiting = shown.values.compactMap(\.waiting) + news.map(\.waiting)
        shown = [:]
        news = []
        for each in waiting { each.resume(returning: false) }
    }

    // A document starts with what its site has as its load is decided.
    private func prepare() {
        let data = try? JSONWriter().write(held(self))
        let held = data.map { data in String(decoding: data, as: UTF8.self) } ?? "{}"
        guard held != starting else { return }
        starting = held
        let controller = view.configuration.userContentController
        controller.removeAllUserScripts()
        Self.addScripts(to: controller, held: held, reader: reader)
    }

    private static func addScripts(to controller: WKUserContentController, held: String, reader: String?) {
        let script = WKUserScript(
            source: WebTabScript.source,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true,
            in: WebTabScript.world
        )
        controller.addUserScript(script)
        let relay = WKUserScript(
            source: WebTabScript.relay,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false,
            in: WebTabScript.world
        )
        controller.addUserScript(relay)
        let site = WKUserScript(
            source: WebTabScript.site(held: held),
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false,
            in: .page
        )
        controller.addUserScript(site)
        if let reader { controller.addUserScript(PageReader.script(reader)) }
    }

    // The address of the frame an action comes of, as its origin: WebKit gives none for some.
    private static func origin(of action: WKNavigationAction) -> String? {
        (action.value(forKey: "sourceFrame") as? WKFrameInfo).map { frame in
            let origin = frame.securityOrigin
            let port = origin.port == 0 ? "" : ":\(origin.port)"
            return "\(origin.protocol)://\(origin.host)\(port)"
        }
    }
}

extension WebTab {
    // What deckit's script in the page tells.
    private func heard(_ body: [String: Any]) {
        switch body["op"] as? String {
        case "icon": icon = body["url"] as? String ?? ""
        case "audible": audible = body["on"] as? Bool ?? false
        default: return
        }
        changed(self)
    }
}

extension WebTab: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView,
        decidePolicyFor action: WKNavigationAction,
        decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
    ) {
        prepare()
        guard let url = action.request.url else { return decisionHandler(.allow) }
        if let scheme = url.scheme?.lowercased(), !Self.shown.contains(scheme) {
            decisionHandler(.cancel)
            return goingOut(self, url.absoluteString, Self.origin(of: action) ?? webView.url?.absoluteString ?? "")
        }
        if action.shouldPerformDownload { return decisionHandler(.download) }
        guard action.targetFrame?.isMainFrame == true else { return decisionHandler(.allow) }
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

    // A new document starts without the last one's icon, sound or notifications, and silent while the page is muted.
    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        forget()
        provisional = false
        failure = nil
        icon = ""
        audible = false
        if muted { mute(true) }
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

    func webView(
        _ webView: WKWebView,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping @MainActor (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
            let trust = challenge.protectionSpace.serverTrust
        else {
            return completionHandler(.performDefaultHandling, nil)
        }
        var error: CFError?
        if SecTrustEvaluateWithError(trust, &error) { return completionHandler(.performDefaultHandling, nil) }
        let host = challenge.protectionSpace.host
        let chain = (SecTrustCopyCertificateChain(trust) as? [SecCertificate]) ?? []
        let leaf = chain.first
        let bytes = leaf.map { leaf in SecCertificateCopyData(leaf) as Data } ?? Data()
        let issuer = chain.dropFirst().first.flatMap { issuer in SecCertificateCopySubjectSummary(issuer) as String? }
        let certificate: [JSONName: JSONValue] = [
            "url": .string(requested?.absoluteString ?? view.url?.absoluteString ?? "https://\(host)/"),
            "host": .string(host),
            "error": .string(error.map { error in CFErrorCopyDescription(error) as String } ?? "not trusted"),
            "fingerprint": .string("sha256/" + Data(SHA256.hash(data: bytes)).base64EncodedString()),
            "subject": .string(leaf.flatMap { leaf in SecCertificateCopySubjectSummary(leaf) as String? } ?? host),
            "issuer": .string(issuer ?? "")
        ]
        if trusting(self, certificate) {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.cancelAuthenticationChallenge, nil)
        }
    }
}

extension WebTab: WKUIDelegate {
    // `origin` is the opening frame's; a window opened with the command key held opens behind. Each press or key in
    // the page opens at most one window.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for action: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        guard (webView as? TabView)?.spend() == true else { return nil }
        let url = action.request.url?.absoluteString ?? ""
        let origin = Self.origin(of: action) ?? webView.url?.absoluteString ?? ""
        return windowOpen(self, url, origin, !action.modifierFlags.contains(.command), configuration)?.view
    }

    func webViewDidClose(_ webView: WKWebView) {
        closing(self)
    }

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

    // A JavaScript dialog of `kind` the frame `frame` asks, its reply handed `reply` once it is answered or refused.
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
        Task { @MainActor in reply(await asking(self, dialog)) }
    }
}
