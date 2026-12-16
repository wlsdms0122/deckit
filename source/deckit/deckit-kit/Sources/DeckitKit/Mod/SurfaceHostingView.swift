//
//  SurfaceHostingView.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import SwiftUI

// The host of a surface's SwiftUI content: `onChange` hears each layout, which a change of its views' state asks for.
@MainActor
final class SurfaceHostingView: NSHostingView<AnyView> {
    // MARK: - Property
    var onChange: (() -> Void)?

    // MARK: - Lifecycle
    override func layout() {
        super.layout()
        onChange?()
    }
}
