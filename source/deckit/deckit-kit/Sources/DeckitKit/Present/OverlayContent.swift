//
//  OverlayContent.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// What a window's overlay draws: each presentation its content placed, under the bounds of what opened it less where
// the overlay is laid or above them, as `MenuPlacement` puts it in the overlay, the rects it is drawn in told to the
// overlay.
struct OverlayContent: View {
    // MARK: - Property
    @ObservedObject var overlay: PresentationOverlay

    var body: some View {
        GeometryReader { room in
            ZStack(alignment: .topLeading) {
                ForEach(overlay.placed, id: \.id) { placed in
                    PlacedContent(
                        content: placed.content.background(
                            GeometryReader { proxy in
                                Color.clear.preference(
                                    key: DrawnRegions.self,
                                    value: [proxy.frame(in: .named(SurfaceReading.space))]
                                )
                            }
                        ),
                        box: placed.bounds.offsetBy(dx: -overlay.origin.x, dy: -overlay.origin.y),
                        gap: placed.gap,
                        room: room.size
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onPreferenceChange(DrawnRegions.self) { regions in
            MainActor.assumeIsolated { overlay.drew(regions) }
        }
    }
}
