//
//  MaterialView.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// A material laid on the stage, rounded at its corners and taking no clicks: the system's glass, `.regular`, where it
// has it, which shows what the window shows under it, or in a clear window what is behind the window; elsewhere the
// visual effect view of its `material`, blurring the same.
public final class MaterialView: NSView {
    public internal(set) var material: NSVisualEffectView.Material = .menu {
        didSet { (effect as? NSVisualEffectView)?.material = material }
    }

    var cornerRadius: CGFloat = 0 {
        didSet {
            layer?.cornerRadius = cornerRadius
            if #available(macOS 26.0, *) { (effect as? NSGlassEffectView)?.cornerRadius = cornerRadius }
        }
    }

    private let effect: NSView

    override init(frame: CGRect) {
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.style = .regular
            effect = glass
        } else {
            effect = EffectView()
        }
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        effect.frame = bounds
        effect.autoresizingMask = [.width, .height]
        addSubview(effect)
    }

    required init?(coder: NSCoder) { nil }

    override public func hitTest(_ point: NSPoint) -> NSView? { nil }
}
