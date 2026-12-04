//
//  StagePage.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// A page laid on a stage: its view, which the stage places and cuts, the rects of it that take the pointer, which
// the stage sets, whether it closed, and a picture of what it draws, by default what its view draws with no web
// content and no visual effect view in it.
@MainActor
public protocol StagePage: AnyObject {
    var view: NSView { get }
    // The rects that take the pointer, from its top left; nil, all of it.
    var inputRegion: [CGRect]? { get set }
    var isClosed: Bool { get }
    func picture() async -> CGImage?
}

extension StagePage {
    public func picture() async -> CGImage? {
        let bounds = view.bounds
        guard bounds.width > 0, bounds.height > 0, let drawn = view.bitmapImageRepForCachingDisplay(in: bounds) else {
            return nil
        }
        view.cacheDisplay(in: bounds, to: drawn)
        return drawn.cgImage
    }
}
