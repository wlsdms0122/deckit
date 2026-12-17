//
//  View+WindowAnchor.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

extension View {
    // MARK: - Public
    // The view marked as the anchor `id` that the mod `mod` may stand a view under, at its rect in the surface's
    // content.
    public func windowAnchor(_ id: String, mod: String) -> some View {
        background(
            GeometryReader { proxy in
                Color.clear.preference(
                    key: WindowAnchors.self,
                    value: [
                        WindowAnchorRect(
                            id: id,
                            rect: proxy.frame(in: .named(SurfaceReading.space)),
                            mod: mod
                        )
                    ]
                )
            }
        )
    }

    // `changed` hears the anchors marked in the view each time they change, to tell them to the window by
    // `WindowHandle.setAnchors`.
    public func onWindowAnchors(_ changed: @escaping @MainActor ([WindowAnchorRect]) -> Void) -> some View {
        onPreferenceChange(WindowAnchors.self) { anchors in
            MainActor.assumeIsolated { changed(anchors) }
        }
    }
}
