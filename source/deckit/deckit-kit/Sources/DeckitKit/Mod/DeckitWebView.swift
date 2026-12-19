//
//  DeckitWebView.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI

// A web page the shell lays where this view is drawn in a mod's window (`shell.web.view`): its frame in the window's
// surface asked of the shell as it is laid and each time it moves or sizes, and the page hidden as the view goes.
// Outside a surface, or once the page is closed, nothing is asked. It is read as the page is, by the shell.
public struct DeckitWebView: View {
    // MARK: - Property
    @Environment(\.surfaceWindow) private var window
    private let page: WebPage

    public var body: some View {
        GeometryReader { proxy in
            let frame = proxy.frame(in: .named(SurfaceReading.space))
            Color.clear
                .onAppear { Self.lay(page, window: window, frame: frame, visible: true) }
                .onChange(of: frame) { _, now in Self.lay(page, window: window, frame: now, visible: true) }
                .onDisappear { Self.lay(page, window: window, frame: frame, visible: false) }
        }
    }

    // MARK: - Initializer
    public init(_ page: WebPage) {
        self.page = page
    }

    // MARK: - Lifecycle
    // `page` asked laid at `frame` in the window `window`'s surface, where it is in one and open.
    static func lay(_ page: WebPage, window: Int?, frame: CGRect, visible: Bool) {
        guard let window, !page.isClosed else { return }
        try? page.place(window: window, frame: frame, visible: visible && !frame.isEmpty)
    }
}
