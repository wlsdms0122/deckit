//
//  PresentationLayer.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import SwiftUI

// The layer at the root of a surface's content where the kit draws what floats over it, so no view that clips its
// own content cuts it: each open presentation under the bounds of what opened it or above them, as `MenuPlacement`
// puts it, over a clear cover that closes it on a press outside it. With `overlay`, the presentations are placed
// there to be drawn in the window's overlay, and the content keeps only the cover.
struct PresentationLayer: ViewModifier {
    // MARK: - Property
    let open: OpenPresentations
    var overlay: PresentationOverlay?

    // MARK: - Public
    func body(content: Content) -> some View {
        content.overlayPreferenceValue(Presentations.self) { presentations in
            GeometryReader { proxy in
                let placed = presentations.map { presentation in
                    PlacedPresentation(
                        id: presentation.id,
                        bounds: proxy[presentation.anchor],
                        content: presentation.content,
                        close: presentation.close,
                        gap: presentation.gap
                    )
                }
                ForEach(placed, id: \.id) { presentation in
                    ZStack(alignment: .topLeading) {
                        PressTracker { phase, _ in
                            if phase == .up { presentation.close() }
                        }
                        if overlay == nil {
                            PlacedContent(
                                content: presentation.content,
                                box: presentation.bounds,
                                gap: presentation.gap,
                                room: proxy.size
                            )
                        }
                    }
                    .onAppear { open.show(presentation) }
                    .onDisappear { open.hide(presentation.id) }
                }
                if let overlay {
                    Color.clear
                        .allowsHitTesting(false)
                        .onAppear { overlay.place(placed) }
                        .onChange(of: placed.map(\.id)) { overlay.place(placed) }
                        .onChange(of: placed.map(\.bounds)) { overlay.place(placed) }
                }
            }
        }
    }
}
