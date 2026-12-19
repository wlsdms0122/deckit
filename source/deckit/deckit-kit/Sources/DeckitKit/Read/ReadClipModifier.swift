//
//  ReadClipModifier.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI

// A scroller's frame as where its content is shown: a part its content marks is read only where its frame meets it,
// and the scrollers holding this one, in the surface's coordinate space.
struct ReadClipModifier: ViewModifier {
    // MARK: - Property
    @Environment(\.readClip) private var outer
    @State private var frame: CGRect?

    // MARK: - Public
    func body(content: Content) -> some View {
        content
            .environment(\.readClip, clip)
            .background(
                GeometryReader { proxy in
                    let now = proxy.frame(in: .named(SurfaceReading.space))
                    Color.clear
                        .onAppear { frame = now }
                        .onChange(of: now) { _, changed in frame = changed }
                }
            )
    }

    // MARK: - Private
    private var clip: CGRect? {
        guard let frame else { return outer }
        return outer.map { $0.intersection(frame) } ?? frame
    }
}
