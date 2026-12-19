//
//  PickedColour.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import Foundation

// A colour a colour picker holds, as `ui.colorPicker` keeps one: its `hue` from 0 to 360 and its `saturation` and
// `value` each from 0 to 1, and its hex as `#rrggbb`.
public struct PickedColour: Equatable, Sendable {
    // MARK: - Property
    public let hue: Double
    public let saturation: Double
    public let value: Double

    public var hex: String {
        let channel = { (offset: Double) in
            let step = (offset + hue / 60).truncatingRemainder(dividingBy: 6)
            return value - value * saturation * max(0, min(step, 4 - step, 1))
        }
        return "#" + [channel(5), channel(3), channel(1)]
            .map { String(format: "%02x", Int(($0 * 255).rounded())) }
            .joined()
    }

    // MARK: - Initializer
    public init(hue: Double, saturation: Double, value: Double) {
        self.hue = min(max(hue, 0), 360)
        self.saturation = min(max(saturation, 0), 1)
        self.value = min(max(value, 0), 1)
    }

    // The colour of `text`, `#rrggbb` or `#rgb` with or without its `#`, nil where it is not one.
    public init?(hex text: String) {
        var digits = text.trimmingCharacters(in: .whitespaces)
        if digits.hasPrefix("#") { digits.removeFirst() }
        guard [3, 6].contains(digits.count), digits.allSatisfy(\.isHexDigit) else { return nil }
        if digits.count == 3 { digits = digits.map { "\($0)\($0)" }.joined() }
        let parts = [0, 2, 4].map { start -> Double in
            let from = digits.index(digits.startIndex, offsetBy: start)
            return Double(Int(digits[from..<digits.index(from, offsetBy: 2)], radix: 16) ?? 0) / 255
        }
        let red = parts[0]
        let green = parts[1]
        let blue = parts[2]
        let high = max(red, green, blue)
        let span = high - min(red, green, blue)
        let hue: Double = if span == 0 {
            0
        } else if high == red {
            60 * ((green - blue) / span).truncatingRemainder(dividingBy: 6)
        } else if high == green {
            60 * ((blue - red) / span + 2)
        } else {
            60 * ((red - green) / span + 4)
        }
        self.init(
            hue: (hue + 360).truncatingRemainder(dividingBy: 360),
            saturation: high == 0 ? 0 : span / high,
            value: high
        )
    }
}
