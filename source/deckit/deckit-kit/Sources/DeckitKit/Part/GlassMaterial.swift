//
//  GlassMaterial.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// The material laid under glass: what is behind the window, blurred through, as the page's glass lays its material.
struct GlassMaterial: NSViewRepresentable {
    // MARK: - Public
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
