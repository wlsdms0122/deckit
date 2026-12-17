//
//  HostedSurface.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/17/26.
//

import AppKit
import SwiftUI
@testable import DeckitKit

// A view hosted 280 points wide in a window away from every screen, its parts read by `reading`.
@MainActor
struct HostedSurface {
    // MARK: - Property
    let window: SurfaceWindow
    let hosting: NSView
    let reading: SurfaceReading

    // MARK: - Initializer
    init(_ root: some View) {
        let window = SurfaceWindow(
            contentRect: CGRect(x: -20000, y: -20000, width: 280, height: 100),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        let reading = SurfaceReading(size: { [window] in window.contentView?.bounds.size ?? .zero }) { _, _ in }
        let framed = root
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .coordinateSpace(.named(SurfaceReading.space))
            .onPreferenceChange(ReadParts.self) { parts in
                MainActor.assumeIsolated { reading.update(parts) }
            }
        let hosting = NSHostingView(rootView: framed)
        window.contentView = hosting
        reading.view = hosting
        self.window = window
        self.hosting = hosting
        self.reading = reading
    }
}
