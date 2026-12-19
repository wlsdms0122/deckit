//
//  View+DragsWindow.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

extension View {
    // MARK: - Public
    // The view marked as a drag region: a press of the primary button on it, but on a text field in it, drags the
    // window the surface is in, as a page's drag region does.
    public func dragsWindow(_ drags: Bool = true) -> some View {
        background(
            GeometryReader { proxy in
                Color.clear.preference(
                    key: DragRegions.self,
                    value: drags ? [proxy.frame(in: .named(SurfaceReading.space))] : []
                )
            }
        )
    }
}
