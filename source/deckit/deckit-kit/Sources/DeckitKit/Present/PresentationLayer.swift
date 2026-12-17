//
//  PresentationLayer.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import SwiftUI

// The layer at the root of a surface's content where the kit draws what floats over it, so no view that clips its
// own content cuts it: each open presentation under the bounds of what opened it, over a clear cover that closes it
// on a press outside it.
struct PresentationLayer: ViewModifier {
    // MARK: - Property
    let open: OpenPresentations

    // MARK: - Public
    func body(content: Content) -> some View {
        content.overlayPreferenceValue(Presentations.self) { presentations in
            if !presentations.isEmpty {
                GeometryReader { proxy in
                    ForEach(presentations, id: \.id) { presentation in
                        let bounds = proxy[presentation.anchor]
                        ZStack(alignment: .topLeading) {
                            Color.clear
                                .contentShape(Rectangle())
                                .onTapGesture { presentation.close() }
                            presentation.content
                                .offset(x: bounds.minX, y: bounds.maxY + 4)
                        }
                        .onAppear { open.show(presentation) }
                        .onDisappear { open.hide(presentation.id) }
                    }
                }
            }
        }
    }
}
