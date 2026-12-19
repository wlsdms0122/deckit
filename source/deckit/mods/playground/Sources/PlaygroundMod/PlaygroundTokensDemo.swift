//
//  PlaygroundTokensDemo.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The kit's tokens drawn: the tones of each look, the glass, the seats' colours and the sizes and type.
struct PlaygroundTokensDemo: View {
    // MARK: - Property
    private static let looks = [false, true]

    let id: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch id {
            case "tone": swatches(PlaygroundSwatch.tones)
            case "glass": glass
            case "seat-colours": swatches(PlaygroundSwatch.seats)
            case "sizes": sizes
            default: EmptyView()
            }
        }
    }

    // MARK: - Private
    @ViewBuilder
    private var glass: some View {
        ForEach(Self.looks, id: \.self) { dark in
            let look = DeckitToken.look(dark: dark)
            PlaygroundBox(dark ? "Dark, glass \(look.glass)" : "Light, glass \(look.glass)") {
                ZStack {
                    LinearGradient(colors: [.orange, .purple, .blue], startPoint: .leading, endPoint: .trailing)
                    RoundedRectangle(cornerRadius: DeckitToken.floatRadius)
                        .fill(look.glassColour.color)
                        .padding(DeckitToken.floatMargin)
                    Text("Glass")
                        .foregroundStyle(look.text.color)
                }
                .frame(height: 96)
                .clipShape(RoundedRectangle(cornerRadius: DeckitToken.controlRadius))
            }
        }
    }

    private var sizes: some View {
        PlaygroundBox("Radii, margins and the body type") {
            VStack(alignment: .leading, spacing: 8) {
                size("controlRadius", DeckitToken.controlRadius)
                size("floatMargin", DeckitToken.floatMargin)
                size("floatRadius", DeckitToken.floatRadius)
                size("floatRoom", DeckitToken.floatRoom)
                Text("Body: \(Int(DeckitToken.body.size)) points, weight \(Int(DeckitToken.body.weight))")
                    .font(DeckitToken.body.font)
                    .lineSpacing(DeckitToken.body.lineSpacing)
            }
        }
    }

    private func swatches(_ found: @escaping (TokenLook) -> [PlaygroundSwatch]) -> some View {
        ForEach(Self.looks, id: \.self) { dark in
            let look = DeckitToken.look(dark: dark)
            PlaygroundBox(dark ? "Dark" : "Light") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), alignment: .leading)], spacing: 6) {
                    ForEach(found(look)) { swatch in
                        HStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(swatch.colour.color)
                                .frame(width: 20, height: 20)
                                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(look.muted.color))
                            Text(swatch.name)
                                .font(.system(size: 11))
                        }
                    }
                }
                .padding(8)
                .background(look.background.color)
            }
        }
    }

    private func size(_ name: String, _ points: Double) -> some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: min(points, 12))
                .strokeBorder(.secondary)
                .frame(width: max(points, 12) * 2, height: 24)
            Text("\(name): \(Int(points))")
                .font(.system(size: 12, design: .monospaced))
        }
    }
}
