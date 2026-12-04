//
//  SurfacePage.swift
//  DeckitWeb
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import WebKit

// A document a mod's page opened beside itself by `window.open('', name)` (ModPage.allowSurface): a page of the
// opener's engine that runs none of deckit's script, the opener's to draw in, taking the pointer only inside its
// `inputRegion` while it has one. It is closed with its opener.
@MainActor
public final class SurfacePage {
    // MARK: - Property
    public let name: String
    public var view: NSView { web }
    public var inputRegion: [CGRect]? {
        get { web.inputRegion }
        set { web.inputRegion = newValue }
    }

    public private(set) var isClosed = false
    // The paths of the files dropped on the page last.
    public var droppedFiles: [String] { web.droppedFiles.map(\.path) }
    let web: WebPageView
    var onClose: () -> Void = {}

    // MARK: - Initializer
    // With the configuration WebKit gives a window the opener opens, its scripts and handlers left out but Menuless.
    init(name: String, configuration: WKWebViewConfiguration) {
        self.name = name
        configuration.userContentController = WKUserContentController()
        configuration.userContentController.addUserScript(WKUserScript(
            source: Menuless.script(posting: nil),
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false,
            in: .page
        ))
        web = WebPageView(frame: .zero, configuration: configuration)
    }

    // MARK: - Public
    public func close() {
        guard !isClosed else { return }
        isClosed = true
        web.stopLoading()
        web.removeFromSuperview()
        onClose()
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
