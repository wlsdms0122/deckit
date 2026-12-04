//
//  StagePage.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// A page laid on a stage: its view, which the stage places and cuts, the rects of it that take the pointer, which
// the stage sets, and whether it closed.
@MainActor
public protocol StagePage: AnyObject {
    var view: NSView { get }
    // The rects that take the pointer, from its top left; nil, all of it.
    var inputRegion: [CGRect]? { get set }
    var isClosed: Bool { get }
}
