//
//  PlaygroundDragDemo.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import Deck
import DeckitKit

// The modifiers at work, as none of them shows anything alone: a press, the wheel, a drag and drop, a window's drag.
struct PlaygroundDragDemo: View {
    // MARK: - Property
    private static let kind = "playground/fruit"
    private static let mark = "basket"

    let id: String
    @State private var presses = 0
    @State private var turned = CGVector.zero
    @State private var basket: [String] = []
    @Environment(\.shellLook) private var look

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch id {
            case "press": press
            case "wheel": wheel
            case "drag-and-drop": dragAndDrop
            case "drags-window": dragsWindow
            default: EmptyView()
            }
        }
    }

    // MARK: - Private
    private var press: some View {
        PlaygroundBox("Press the box") {
            area("Pressed \(presses) times")
                .press { presses += 1 }
        }
    }

    private var wheel: some View {
        PlaygroundBox("Turn the wheel over the box") {
            area("Turned \(Int(turned.dx)) across, \(Int(turned.dy)) down")
                .wheel { step in
                    turned = CGVector(dx: turned.dx + step.dx, dy: turned.dy + step.dy)
                }
        }
    }

    private var dragAndDrop: some View {
        PlaygroundBox("Drag a fruit into the basket") {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    ForEach(PlaygroundFruit.all.filter { $0.kind == .option }.prefix(4)) { fruit in
                        Text(fruit.name)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(look.token.hover.color))
                            .dragSource(
                                DragCarried(kind: Self.kind, payload: .string(fruit.name), text: fruit.name)
                            )
                    }
                }
                area(basket.isEmpty ? "The basket is empty" : basket.joined(separator: ", "))
                    .dropMark(Self.mark)
                    .dropTarget(
                        kind: Self.kind,
                        placeAt: { _, _ in DropPlace(mark: Self.mark) },
                        onDrop: { payload, _ in
                            if case let .string(name) = payload { basket.append(name) }
                        }
                    )
            }
            .dragArea()
        }
    }

    private var dragsWindow: some View {
        PlaygroundBox("A drag on the strip moves the window") {
            area("Drag here")
                .dragsWindow()
        }
    }

    private func area(_ words: String) -> some View {
        Text(words)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(
                RoundedRectangle(cornerRadius: DeckitToken.controlRadius)
                    .fill(look.token.fill.color)
            )
            .contentShape(Rectangle())
    }
}
