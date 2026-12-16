//
//  Sweep.swift
//  SurfaceProbeMod
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI
import DeckitKit

// A white button 60 by 30 points at (10, 220), its middle (40, 235), that moves a red block of 20 points from (10,
// 260) to (370, 260) in three seconds and back on the next press, marked as animating while it moves.
struct Sweep: View {
    // MARK: - Property
    @State private var place = 0.0
    @State private var moving = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                moving = true
                withAnimation(.linear(duration: 3)) {
                    place = place == 0 ? 360 : 0
                } completion: {
                    moving = false
                }
            } label: {
                Text("Move")
                    .frame(width: 60, height: 30)
                    .background(Color.white)
            }
            .buttonStyle(.plain)
            Color(red: 1, green: 0, blue: 0)
                .frame(width: 20, height: 20)
                .offset(x: place)
                .animating(moving)
        }
        .padding(.leading, 10)
        .padding(.top, 220)
    }

    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
