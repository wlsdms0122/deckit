//
//  KeyGated.swift
//  DeckitShell
//
//  Created by JSilver on 12/7/26.
//

import AppKit

// A window a view takes the keyboard of only as `mayTake(view, pressed)` lets it, `pressed` the view a press of the
// machine's pointer being handled now went down on; nil, any view.
@MainActor
protocol KeyGated: NSWindow {
    var mayTake: ((NSView, NSView?) -> Bool)? { get set }
}
