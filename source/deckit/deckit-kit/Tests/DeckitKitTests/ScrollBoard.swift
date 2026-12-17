//
//  ScrollBoard.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
@testable import DeckitKit

// A scroll view 200 by 100 of content 1000 high, whose top it tells from the surface's top.
struct ScrollBoard: View {
    // MARK: - Property
    let probe: WheelProbe

    var body: some View {
        ScrollView {
            Color.clear
                .frame(width: 200, height: 1000)
                .background(
                    GeometryReader { proxy in
                        let top = proxy.frame(in: .named(SurfaceReading.space)).minY
                        Color.clear
                            .onAppear { probe.top = top }
                            .onChange(of: top) { _, now in probe.top = now }
                    }
                )
        }
        .frame(width: 200, height: 100)
    }
}
