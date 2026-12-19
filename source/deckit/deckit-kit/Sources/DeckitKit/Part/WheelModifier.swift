//
//  WheelModifier.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// A view that takes the wheel of its surface where it is laid, `action` hearing each turn over it.
struct WheelModifier: ViewModifier {
    // MARK: - Property
    let action: (CGVector) -> Void
    @Environment(\.surfaceWheel) private var wheel
    @State private var id = UUID()

    // MARK: - Public
    func body(content: Content) -> some View {
        content
            .background(
                GeometryReader { proxy in
                    let frame = proxy.frame(in: .named(SurfaceReading.space))
                    Color.clear
                        .onAppear { wheel?.hold(id, at: frame, action) }
                        .onChange(of: frame) { _, laid in wheel?.hold(id, at: laid, action) }
                }
            )
            .onDisappear { wheel?.drop(id) }
    }
}
