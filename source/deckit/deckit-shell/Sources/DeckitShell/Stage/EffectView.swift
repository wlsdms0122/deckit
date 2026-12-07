//
//  EffectView.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// A visual effect view that blends within its window, so it blurs what the window shows under it; in a clear window,
// which shows nothing under it, it blurs what is behind the window.
final class EffectView: NSVisualEffectView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        blendingMode = window?.isOpaque == false ? .behindWindow : .withinWindow
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        blendingMode = .withinWindow
        state = .active
    }

    required init?(coder: NSCoder) { nil }
}
