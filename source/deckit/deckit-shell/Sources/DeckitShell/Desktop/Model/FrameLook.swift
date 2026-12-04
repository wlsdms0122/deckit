//
//  FrameLook.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// What a window's frame is drawn in, read of the custom properties on a page's root (Token), as a window's material
// wears them: its body's ground (`--deckit-background`) and the rim inside its edge (`--deckit-rim`), its shadow while
// key (`--deckit-shadow-key`) and while not (`--deckit-shadow-inactive`), and its title, as large as the body's text
// (`--deckit-type-body`), in the text's colour (`--deckit-text`) while key and the muted one (`--deckit-muted`) while
// not, and each seat colour's (`--deckit-seat-<name>`) by its name. What a property does not give is clear, or 13 for
// the size.
struct FrameLook: Equatable {
    // One layer of a shadow: the widest of those a property lists.
    struct Shadow: Equatable {
        let colour: NSColor
        let y: Double
        let blur: Double
    }

    // MARK: - Property
    let ground: NSColor
    let rim: NSColor
    let keyShadow: Shadow
    let shadow: Shadow
    let titleSize: Double
    let title: NSColor
    let mutedTitle: NSColor
    let seats: [String: NSColor]

    // MARK: - Initializer
    init(_ properties: [String: String]) {
        let colour = { (name: String) in properties[name].flatMap(Self.colourIn) ?? .clear }
        ground = colour("--deckit-background")
        rim = colour("--deckit-rim")
        keyShadow = Self.shadowOf(properties["--deckit-shadow-key"] ?? "")
        shadow = Self.shadowOf(properties["--deckit-shadow-inactive"] ?? "")
        titleSize = Self.lengthsIn(properties["--deckit-type-body"] ?? "").first ?? 13
        title = colour("--deckit-text")
        mutedTitle = colour("--deckit-muted")
        let prefix = "--deckit-seat-"
        seats = Dictionary(uniqueKeysWithValues: properties.keys.filter { $0.hasPrefix(prefix) }.map { name in
            (String(name.dropFirst(prefix.count)), colour(name))
        })
    }

    // MARK: - Private
    // The first colour written in `value`, as `#rgb`, `#rrggbb`, `rgb(r, g, b)` or `rgba(r, g, b, a)`.
    static func colourIn(_ value: String) -> NSColor? {
        if let hash = value.firstIndex(of: "#") {
            let hex = value[value.index(after: hash)...].prefix { $0.isHexDigit }
            let digits = hex.count == 3 ? hex.map { "\($0)\($0)" }.joined() : String(hex)
            guard digits.count == 6, let rgb = Int(digits, radix: 16) else { return nil }
            return NSColor(
                srgbRed: Double(rgb >> 16 & 255) / 255,
                green: Double(rgb >> 8 & 255) / 255,
                blue: Double(rgb & 255) / 255,
                alpha: 1
            )
        }
        guard let rgb = value.range(of: "rgb"),
            let open = value[rgb.upperBound...].firstIndex(of: "("),
            let close = value[open...].firstIndex(of: ")")
        else { return nil }
        let parts = value[value.index(after: open)..<close].split(separator: ",").compactMap { part in
            Double(part.trimmingCharacters(in: .whitespaces))
        }
        guard parts.count >= 3 else { return nil }
        return NSColor(
            srgbRed: parts[0] / 255,
            green: parts[1] / 255,
            blue: parts[2] / 255,
            alpha: parts.count > 3 ? parts[3] : 1
        )
    }

    // The layer of the widest blur of a box shadow `value`, each layer `x y blur [spread] colour`, apart by commas.
    private static func shadowOf(_ value: String) -> Shadow {
        var layers: [String] = [""]
        var depth = 0
        for character in value {
            if character == "(" { depth += 1 }
            if character == ")" { depth -= 1 }
            if character == ",", depth == 0 { layers.append("") } else { layers[layers.count - 1].append(character) }
        }
        let widest = layers.map { layer in (layer, lengthsIn(layer)) }.max { one, other in
            (one.1.count > 2 ? one.1[2] : 0) < (other.1.count > 2 ? other.1[2] : 0)
        }
        guard let (layer, lengths) = widest, lengths.count > 2 else { return Shadow(colour: .clear, y: 0, blur: 0) }
        return Shadow(colour: colourIn(layer) ?? .clear, y: lengths[1], blur: lengths[2])
    }

    // The lengths written in `value` outside parentheses, each a number of px or a bare 0, in order.
    private static func lengthsIn(_ value: String) -> [Double] {
        var outside = ""
        var depth = 0
        for character in value {
            if character == "(" { depth += 1 }
            if depth == 0 { outside.append(character) }
            if character == ")" { depth -= 1 }
        }
        return outside.split(whereSeparator: { $0 == " " || $0 == "/" }).compactMap { word in
            word.hasSuffix("px") ? Double(word.dropLast(2)) : word == "0" ? 0 : nil
        }
    }
}
