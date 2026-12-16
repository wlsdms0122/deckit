//
//  Controls.swift
//  SurfaceProbeMod
//
//  Created by JSilver on 12/16/26.
//

import SwiftUI

// The probe's controls at the top left of its window: a button 80 by 30 points at (10, 10), its middle (50, 25), and a
// text field 160 by 30 at (100, 10), its middle (180, 25), each white.
struct Controls: View {
    // MARK: - Property
    @ObservedObject var input: ProbeInput

    var body: some View {
        HStack(spacing: 10) {
            Button {
                input.clicks += 1
            } label: {
                Text("Press")
                    .frame(width: 80, height: 30)
                    .background(Color.white)
            }
            .buttonStyle(.plain)
            TextField("Text", text: $input.text)
                .textFieldStyle(.plain)
                .frame(width: 160, height: 30)
                .background(Color.white)
        }
        .padding(10)
    }

    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
