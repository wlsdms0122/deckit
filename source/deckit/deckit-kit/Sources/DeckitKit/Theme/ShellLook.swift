//
//  ShellLook.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation
import Deck

// The look the shell tells, as a page wears it: dark or light by the content's background, and the person's text
// font and size where they chose them. `token` is the kit's token in it.
public struct ShellLook: Equatable, Sendable {
    // MARK: - Property
    // The look before the shell tells one: the token's fallback theme, dark.
    public static let fallback = ShellLook(dark: true, textFont: nil, textSize: nil)
    // Under this luma a background is dark, as the token reads it.
    private static let darkLuma = 140.0

    public let dark: Bool
    public let textFont: String?
    public let textSize: Double?

    public var token: TokenLook {
        DeckitToken.look(dark: dark)
    }

    // MARK: - Initializer
    public init(dark: Bool, textFont: String?, textSize: Double?) {
        self.dark = dark
        self.textFont = textFont
        self.textSize = textSize
    }

    // What `theme-setup` answers and `theme-change` tells: `{ theme, fonts }`, the theme's `contentBg` a `#rrggbb`.
    init(told: JSONValue) {
        let members: [JSONName: JSONValue] = if case let .object(members) = told { members } else { [:] }
        var dark = Self.fallback.dark
        if case let .object(theme)? = members["theme"], case let .string(background)? = theme["contentBg"],
            let luma = Self.luma(of: background) {
            dark = luma < Self.darkLuma
        }
        let fonts: [JSONName: JSONValue] = if case let .object(fonts)? = members["fonts"] { fonts } else { [:] }
        let textFont: String? = if case let .string(text)? = fonts["text"] { text } else { nil }
        let textSize: Double? = if case let .number(size)? = fonts["size"] { size } else { nil }
        self.init(dark: dark, textFont: textFont, textSize: textSize)
    }

    // MARK: - Private
    private static func luma(of colour: String) -> Double? {
        var digits = colour.hasPrefix("#") ? String(colour.dropFirst()) : ""
        if digits.count == 3 { digits = digits.map { "\($0)\($0)" }.joined() }
        guard digits.count == 6, let value = Int(digits, radix: 16) else { return nil }
        let red = Double((value >> 16) & 0xff)
        let green = Double((value >> 8) & 0xff)
        let blue = Double(value & 0xff)
        return 0.299 * red + 0.587 * green + 0.114 * blue
    }
}
