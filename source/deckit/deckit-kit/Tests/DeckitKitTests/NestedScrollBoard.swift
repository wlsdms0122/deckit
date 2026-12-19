//
//  NestedScrollBoard.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI
@testable import DeckitKit

// A scroll view 200 by 100 of content 1000 high, whose top it tells from the surface's top, holding at its top a
// scroller of its own 200 by 40 that scrolls sideways alone, and below it words a person can select.
struct NestedScrollBoard: View {
    // MARK: - Property
    let probe: WheelProbe

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ScrollView(.horizontal) {
                    Color.clear
                        .frame(width: 600, height: 40)
                }
                .frame(width: 200, height: 40)
                DeckitSelectableText("Words a person can select")
                    .frame(width: 200, height: 40)
                Color.clear
                    .frame(width: 200, height: 920)
            }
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
