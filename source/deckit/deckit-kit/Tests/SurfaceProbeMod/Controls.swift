//
//  Controls.swift
//  SurfaceProbeMod
//
//  Created by JSilver on 12/16/26.
//

import SwiftUI
import DeckitKit

// The probe's controls at the top left of its window, in a toolbar a seat reads, each white and each read: a button 80
// by 30 points at (10, 10), its middle (50, 25), a text field 160 by 30 at (100, 10), its middle (180, 25), and a
// menu's button after it whose items Alpha and Beta title the window `menu <item>`.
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
            .read(role: "button", name: "Press")
            TextField("Text", text: $input.text)
                .textFieldStyle(.plain)
                .frame(width: 160, height: 30)
                .background(Color.white)
                .read(role: "textbox", name: "Text", value: input.text)
            MenuButton(
                "Menu",
                items: ["Alpha", "Beta"].map { item in MenuItem(item) { input.choose(item) } }
            )
            .frame(height: 30)
            .background(Color.white)
        }
        .frame(height: 30)
        .clipped()
        .read(role: "toolbar", name: "Tools")
        .padding(10)
    }

    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
