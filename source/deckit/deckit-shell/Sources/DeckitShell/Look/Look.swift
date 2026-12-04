//
//  Look.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire

// What the desktop wears, as every page does: the custom properties on a page's root, each layer over the one before,
// the kit's token in the theme's look, the person's fonts, then the root custom properties of each style for every
// page, in the order they are worn. The desktop is told each new one.
@MainActor
final class Look {
    // MARK: - Property
    // Whether the look is dark.
    var dark: Bool { theme.dark }
    private(set) var properties: [String: String] = [:]

    private let theme: Theme
    private let fonts: Fonts
    private let style: Style
    private weak var desktop: Desktop?

    // MARK: - Initializer
    init(theme: Theme, fonts: Fonts, style: Style, desktop: Desktop) {
        self.theme = theme
        self.fonts = fonts
        self.style = style
        self.desktop = desktop
        theme.onChange = { [weak self] in self?.read() }
        style.onChange = { [weak self] in self?.read() }
        read()
    }

    // MARK: - Public
    // Returns once the styles read so far are worn.
    func settled() async {
        await style.settled()
    }

    // The layers worn in the look, `dark` or light, with the person's `fonts` and the `styles` for every page.
    static func layered(dark: Bool, fonts: JSONValue, styles: [String]) -> [String: String] {
        var next = Token.of(dark: dark)
        if case let .object(chosen) = fonts {
            if let text = chosen["text"]?.string {
                let family = text.replacingOccurrences(of: #"([\\"])"#, with: #"\\$1"#, options: .regularExpression)
                next["--deckit-text-font"] = "\"\(family)\", \(next["--deckit-font"] ?? "")"
            }
            if let size = chosen["size"]?.finite { next["--deckit-text-size"] = "\(Int(size))px" }
        }
        for css in styles {
            next.merge(RootProperties(css).values) { _, worn in worn }
        }
        return next
    }

    // MARK: - Private
    private func read() {
        let next = Self.layered(dark: theme.dark, fonts: fonts.now, styles: style.styles(of: nil))
        guard next != properties else { return }
        properties = next
        desktop?.properties = next
    }
}
