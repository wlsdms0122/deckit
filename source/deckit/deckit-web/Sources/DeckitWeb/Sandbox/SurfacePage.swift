//
//  SurfacePage.swift
//  DeckitWeb
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import WebKit
import Deck
import DeckitSystem

// A document a mod's page opened beside itself by `window.open('', name)` (ModPage.allowSurface): a page of the
// opener's engine that runs none of deckit's script but the opener's reader, the opener's to draw in, taking the
// pointer only inside its `inputRegion` while it has one. It is closed with its opener. As a page, it asks its dialogs
// of the opener's `dialogs`, and loads and is told nothing of deckit's.
@MainActor
public final class SurfacePage: Page, ReadPage {
    // MARK: - Property
    public let name: String
    public var view: NSView { web }
    public var inputRegion: [CGRect]? {
        get { web.inputRegion }
        set { web.inputRegion = newValue }
    }

    public weak var listener: (any PageListener)?
    public private(set) var isClosed = false
    public var isGone: Bool { isClosed }
    public var runsSource: Bool { false }
    // The paths of the files dropped on the page last.
    public var droppedFiles: [String] { web.droppedFiles.map(\.path) }
    let web: WebPageView
    var onClose: () -> Void = {}
    weak var dialogs: PageDialogs?
    private let ui: PageUI

    // MARK: - Initializer
    // With the configuration WebKit gives a window the opener opens, run off screen, clear where its document draws
    // nothing (an overlay over its page), its scripts and handlers left out but menuless, and given a `reader`, it, its
    // word handed to `heard` with the view that posted it.
    init(
        name: String,
        configuration: WKWebViewConfiguration,
        reader: String?,
        heard: @escaping @MainActor (WKWebView?, String, Int) -> Void
    ) {
        self.name = name
        configuration.preferences.runOffScreen()
        let content = WKUserContentController()
        configuration.userContentController = content
        let ui = PageUI()
        self.ui = ui
        ui.menuless(content)
        if let reader {
            content.addUserScript(PageReader.script(reader))
            content.add(MessageHandler(nil, heard: heard), contentWorld: Messages.world, name: Messages.handler)
        }
        web = WebPageView(frame: .zero, configuration: configuration)
        web.runWhileCovered()
        web.drawNoBackground()
        web.uiDelegate = ui
        ui.asking = { [weak self] dialog in
            guard let self else { return nil }
            return await dialogs?.ask(self, dialog)
        }
    }

    // MARK: - Public
    public func load() {}

    public func tell(_ message: JSONValue) {}

    // The value of `globalThis.deckitReader?.<call>` in the page's main frame, deckit's world; nil once it is closed,
    // where it is null or the evaluation throws.
    public func reader(_ call: String) async -> JSONValue? {
        guard !isClosed else { return nil }
        return await PageReader.ask(call, of: web)
    }

    // What the page draws now; while a dialog waits, what it drew last, or nothing; nothing once it is closed.
    public func picture() async -> CGImage? {
        guard !isClosed else { return nil }
        return await ui.picture(of: web)
    }

    // The page stops, its dialogs refused.
    public func close() {
        guard !isClosed else { return }
        isClosed = true
        ui.refuse()
        web.stopLoading()
        web.removeFromSuperview()
        onClose()
        dialogs?.ended(self)
    }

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

    // MARK: - Private
}
