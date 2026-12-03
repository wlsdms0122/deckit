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
    let web: WebPageView
    var onClose: () -> Void = {}

    // MARK: - Initializer
    // With the configuration WebKit gives a window the opener opens, its scripts and handlers left out.
    init(name: String, configuration: WKWebViewConfiguration) {
        self.name = name
        configuration.userContentController = WKUserContentController()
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

    // MARK: - Private
}
