//
//  StageView.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// A stage's view: flipped, so its pages' frames are from its top left.
final class StageView: NSView {
    override var isFlipped: Bool { true }
}
