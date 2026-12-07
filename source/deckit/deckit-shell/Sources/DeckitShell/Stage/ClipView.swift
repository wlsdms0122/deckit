//
//  ClipView.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// What a page is cut to: flipped like the stage, drawing nothing, and taking no clicks where its page is not, nor
// outside its rounded corners.
final class ClipView: NSView {
    override var isFlipped: Bool { true }

    var cornerRadius: CGFloat = 0 {
        didSet { layer?.cornerRadius = cornerRadius }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        clipsToBounds = true
    }

    required init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let inside = convert(point, from: superview)
        if cornerRadius > 0,
            !NSBezierPath(roundedRect: bounds, xRadius: cornerRadius, yRadius: cornerRadius).contains(inside)
        {
            return nil
        }
        let hit = super.hitTest(point)
        return hit === self ? nil : hit
    }
}
