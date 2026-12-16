//
//  WebStagePage.swift
//  DeckitApp
//
//  Created by JSilver on 12/15/26.
//

import AppKit
import WebKit
import DeckitShell

// A web page's view as a stage page, for a picture only: the web page is laid in a mod's page as a view of its own,
// which the mod's page's picture does not draw. Its picture is what the web page draws now.
@MainActor
final class WebStagePage: StagePage {
    // MARK: - Property
    var view: NSView { web }
    var inputRegion: [CGRect]?
    var isClosed: Bool { web.superview == nil }
    private let web: WKWebView

    // MARK: - Initializer
    init(_ web: WKWebView) {
        self.web = web
    }

    // MARK: - Public
    func picture() async -> CGImage? {
        await withCheckedContinuation { (done: CheckedContinuation<CGImage?, Never>) in
            web.takeSnapshot(with: nil) { image, _ in
                done.resume(returning: image?.cgImage(forProposedRect: nil, context: nil, hints: nil))
            }
        }
    }
}
