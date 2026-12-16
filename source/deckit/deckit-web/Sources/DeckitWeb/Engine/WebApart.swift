//
//  WebApart.swift
//  DeckitWeb
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import DeckitSystem

// A web page a mod's page shows apart, as its web.window asks: `view` the web page, `page` the web page as the page
// that asks its dialogs, `embedder` the mod's page that asked, `title` as it asked. `close()` closes the web page;
// `closed` is heard once as it closes, however it closes; `pressed` is heard on each press of the mouse's button in it;
// `retitled` hears what its window is titled as the web page changes (WebLabel).
@MainActor
public final class WebApart {
    // MARK: - Property
    public let view: NSView
    public weak var page: (any Page)?
    public weak var embedder: (any Page)?
    public let title: String
    public var closed: () -> Void = {}
    public var pressed: () -> Void = {}
    public var retitled: (String) -> Void = { _ in }
    private let closing: () -> Void

    // MARK: - Initializer
    init(view: NSView, page: any Page, embedder: any Page, title: String, close: @escaping () -> Void) {
        self.view = view
        self.page = page
        self.embedder = embedder
        self.title = title
        closing = close
    }

    // MARK: - Public
    public func close() {
        closing()
    }
}
