//
//  SurfaceSource.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import SwiftUI

// What draws the surface of a window: its content hosted in a borderless window of its own, far off any screen,
// ordered in but never activated, at the size the app lays the surface. Each tick, once something changed, its layer
// tree is rendered into the surface's back buffer; while the app still uses that buffer, it stays changed and the next
// tick tries again.
@MainActor
final class SurfaceSource {
    // MARK: - Property
    private static let origin = CGPoint(x: -20000, y: -20000)
    private static let size = CGSize(width: 1, height: 1)

    private let id: Int
    private let frames: SurfaceFrames
    private let window: SurfaceWindow
    private let view: NSView
    private var ticker: SurfaceTicker?
    private var changed = true

    // MARK: - Initializer
    init(id: Int, content: WindowContent, frames: SurfaceFrames) {
        self.id = id
        self.frames = frames
        window = SurfaceWindow(
            contentRect: CGRect(origin: Self.origin, size: Self.size),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        switch content {
        case let .view(root):
            let hosting = SurfaceHostingView(rootView: root)
            view = hosting
            hosting.onChange = { [weak self] in self?.changed = true }

        case let .appKit(appKit):
            view = appKit
        }
        view.wantsLayer = true
        window.contentView = view
        window.onChange = { [weak self] in self?.changed = true }
        window.orderFrontRegardless()
        let ticker = SurfaceTicker { [weak self] in self?.tick() }
        self.ticker = ticker
        ticker.start()
    }

    // MARK: - Public
    // The app laid the surface at `width` by `height` points times `scale`.
    func sized(width: Double, height: Double, scale: Double) throws {
        try frames.size(id, width: width, height: height, scale: scale)
        window.setFrame(CGRect(origin: Self.origin, size: CGSize(width: width, height: height)), display: false)
        changed = true
    }

    func end() {
        ticker?.stop()
        ticker = nil
        frames.forget(id)
        window.orderOut(nil)
        window.close()
    }

    // MARK: - Private
    private func tick() {
        guard changed, let layer = view.layer else { return }
        view.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        do {
            if try frames.render(id, layer) { changed = false }
        } catch {
            log("surface \(id) not rendered: \(error)")
        }
    }
}
