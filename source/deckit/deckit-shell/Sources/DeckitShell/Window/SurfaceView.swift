//
//  SurfaceView.swift
//  DeckitShell
//
//  Created by JSilver on 12/16/26.
//

import AppKit

// The content of a window whose page lays none of its own: what the page's process shows of the window, laid where the
// window holds it, and closed with the window. It shows nothing yet.
@MainActor
public final class SurfaceView: OverlaySurface {
    // MARK: - Property
    public let view: NSView = NSView()
    public var inputRegion: [CGRect]?
    public private(set) var isClosed = false

    // MARK: - Initializer
    public init() {}

    // MARK: - Public
    public func picture() async -> CGImage? {
        nil
    }

    public func close() {
        isClosed = true
    }
}
