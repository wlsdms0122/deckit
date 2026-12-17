//
//  OverlayContent.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// What a window's overlay draws: each presentation its content placed, under the bounds of what opened it less where
// the overlay is laid, the rects it is drawn in told to the overlay.
struct OverlayContent: View {
    // MARK: - Property
    @ObservedObject var overlay: PresentationOverlay

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(overlay.placed, id: \.id) { placed in
                placed.content
                    .background(
                        GeometryReader { proxy in
                            Color.clear.preference(
                                key: DrawnRegions.self,
                                value: [proxy.frame(in: .named(SurfaceReading.space))]
                            )
                        }
                    )
                    .offset(x: placed.bounds.minX - overlay.origin.x, y: placed.bounds.maxY + 4 - overlay.origin.y)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onPreferenceChange(DrawnRegions.self) { regions in
            MainActor.assumeIsolated { overlay.drew(regions) }
        }
    }
}
