//
//  DeckitAppIcon.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import AppKit
import SwiftUI

// A mod's app icon, as `ui.appIcon` draws one: `icon`, an SVG's text as deckit answers a mod's icon, drawn as an
// image, or the default app glyph where it is empty or draws nothing, `size` on a side. With `alt` it is read as an
// `img` named by it; without, as where a visible name names the mod, it is not read.
public struct DeckitAppIcon: View {
    // MARK: - Property
    private let image: NSImage?
    private let size: AppIconSize
    private let alt: String

    public var body: some View {
        if alt.isEmpty {
            picture
        } else {
            picture.read(role: "img", name: alt)
        }
    }

    // MARK: - Initializer
    public init(_ icon: String, size: AppIconSize = .row, alt: String = "") {
        image = icon.isEmpty ? nil : NSImage(data: Data(icon.utf8))
        self.size = size
        self.alt = alt
    }

    // MARK: - Private
    @ViewBuilder
    private var picture: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable()
            } else {
                Image(systemName: "app.dashed").resizable()
            }
        }
        .aspectRatio(contentMode: .fit)
        .frame(width: size.points, height: size.points)
    }
}
