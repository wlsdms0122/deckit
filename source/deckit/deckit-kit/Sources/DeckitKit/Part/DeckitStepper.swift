//
//  DeckitStepper.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// A number field with a step down and a step up, as `ui.stepper` draws one: Return, a step, or Up and Down in the field
// set `value`, rounded to `step` and kept within `range`. It is read as a `spinbutton` named by `label`, its value the
// number and `unit`, between a `button` "Decrease" and a `button` "Increase".
public struct DeckitStepper: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    @Binding private var value: Double
    @State private var text = ""
    private let label: String
    private let range: ClosedRange<Double>
    private let step: Double
    private let unit: String

    public var body: some View {
        let token = look.token
        HStack(spacing: 2) {
            stepButton("minus", title: "Decrease") { commit(value - step) }
            StepperField(
                text: $text,
                label: label,
                color: NSColor(token.text.color),
                stepped: { direction in commit(typed + direction * step) },
                submitted: { commit(typed) }
            )
            .frame(width: 48)
            .read(role: "spinbutton", name: label, value: shown)
            stepButton("plus", title: "Increase") { commit(value + step) }
        }
        .padding(.horizontal, 4)
        .frame(minHeight: 24)
        .background(RoundedRectangle(cornerRadius: DeckitToken.controlRadius).fill(token.hover.color))
        .onAppear { text = shown }
        .onChange(of: value) { text = shown }
    }

    // MARK: - Initializer
    public init(
        value: Binding<Double>,
        label: String,
        range: ClosedRange<Double> = -Double.greatestFiniteMagnitude...Double.greatestFiniteMagnitude,
        step: Double = 1,
        unit: String = ""
    ) {
        _value = value
        self.label = label
        self.range = range
        self.step = step
        self.unit = unit
    }

    // MARK: - Public
    // `number` rounded to `step` and kept within `range`.
    public static func clamp(_ number: Double, range: ClosedRange<Double>, step: Double) -> Double {
        let rounded = step > 0 ? (number / step).rounded() * step : number
        return min(range.upperBound, max(range.lowerBound, rounded))
    }

    // MARK: - Private
    private var shown: String {
        Self.words(value) + unit
    }

    private var typed: Double {
        Self.number(text, unit: unit) ?? value
    }

    private func commit(_ number: Double) {
        value = Self.clamp(number, range: range, step: step)
        text = shown
    }

    private func stepButton(_ symbol: String, title: String, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(look.token.muted.color)
                .frame(width: 16, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
        .read(role: "button", name: title)
    }

    // The number in `text`, its `unit` after it or not, or nil where there is none.
    private static func number(_ text: String, unit: String) -> Double? {
        let bare = unit.isEmpty ? text : text.replacingOccurrences(of: unit, with: "")
        return Double(bare.trimmingCharacters(in: .whitespaces))
    }

    // `number` with at most four places, as the web part shows it.
    private static func words(_ number: Double) -> String {
        let places = (number * 10_000).rounded() / 10_000
        return places == places.rounded() ? String(Int(places)) : String(places)
    }
}
