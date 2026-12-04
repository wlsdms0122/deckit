//
//  ApartContent.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// A web page shown apart, as the content of its window on the stage: closed with its window.
@MainActor
final class ApartContent: StagePage {
    // MARK: - Property
    let view: NSView
    var inputRegion: [CGRect]?
    var isClosed = false

    // MARK: - Initializer
    init(_ view: NSView) {
        self.view = view
    }
}
