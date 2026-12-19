//
//  DeckitColorPicker.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI

// A colour picker, as `ui.colorPicker` fills its card: an area picking `colour`'s saturation across and its value
// down, a strip picking its hue, each by a press and its drag, and a field of its hex beside a swatch of it, a hex
// typed there picking it. The area and the strip read as `slider`s named `Saturation and brightness` and `Hue` with
// their values, the field as a `textbox` named `Hex`, as the page's picker reads.
public struct DeckitColorPicker: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    @Binding private var colour: PickedColour
    @State private var typed = ""

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            area
            strip
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: DeckitToken.controlRadius)
                    .fill(Self.shown(colour))
                    .frame(width: 34, height: 34)
                DeckitField(text: $typed, label: "Hex") {
                    EmptyView()
                }
            }
        }
        .onAppear { typed = colour.hex }
        .onChange(of: colour) { _, picked in
            if PickedColour(hex: typed)?.hex != picked.hex { typed = picked.hex }
        }
        .onChange(of: typed) { _, text in
            if let picked = PickedColour(hex: text), picked.hex != colour.hex { colour = picked }
        }
    }

    // MARK: - Initializer
    public init(colour: Binding<PickedColour>) {
        _colour = colour
    }

    // MARK: - Private
    private static func shown(_ colour: PickedColour) -> Color {
        Color(hue: colour.hue / 360, saturation: colour.saturation, brightness: colour.value)
    }

    private var area: some View {
        let pure = Color(hue: colour.hue / 360, saturation: 1, brightness: 1)
        let light = Color(hue: 0, saturation: 0, brightness: 1)
        let dark = Color(hue: 0, saturation: 0, brightness: 0)
        return GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                pure
                LinearGradient(colors: [light, light.opacity(0)], startPoint: .leading, endPoint: .trailing)
                LinearGradient(colors: [dark, dark.opacity(0)], startPoint: .bottom, endPoint: .top)
                knob(14)
                    .position(
                        x: colour.saturation * proxy.size.width,
                        y: (1 - colour.value) * proxy.size.height
                    )
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { drag in
                    colour = PickedColour(
                        hue: colour.hue,
                        saturation: drag.location.x / max(proxy.size.width, 1),
                        value: 1 - drag.location.y / max(proxy.size.height, 1)
                    )
                }
            )
        }
        .frame(height: 140)
        .clipShape(RoundedRectangle(cornerRadius: DeckitToken.controlRadius))
        .read(role: "slider", name: "Saturation and brightness", value: colour.hex)
    }

    private var strip: some View {
        let hues = stride(from: 0.0, through: 1.0, by: 1.0 / 6).map { Color(hue: $0, saturation: 1, brightness: 1) }
        return GeometryReader { proxy in
            ZStack(alignment: .leading) {
                LinearGradient(colors: hues, startPoint: .leading, endPoint: .trailing)
                    .clipShape(Capsule())
                knob(18)
                    .position(x: colour.hue / 360 * proxy.size.width, y: proxy.size.height / 2)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { drag in
                    colour = PickedColour(
                        hue: drag.location.x / max(proxy.size.width, 1) * 360,
                        saturation: colour.saturation,
                        value: colour.value
                    )
                }
            )
        }
        .frame(height: 14)
        .read(role: "slider", name: "Hue", value: String(Int(colour.hue.rounded())))
    }

    private func knob(_ size: Double) -> some View {
        Circle()
            .fill(Self.shown(colour))
            .overlay(Circle().strokeBorder(look.token.text.color, lineWidth: 2))
            .frame(width: size, height: size)
            .allowsHitTesting(false)
    }
}
