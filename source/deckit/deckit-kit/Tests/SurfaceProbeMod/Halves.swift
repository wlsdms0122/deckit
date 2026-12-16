//
//  Halves.swift
//  SurfaceProbeMod
//
//  Created by JSilver on 12/16/26.
//

import SwiftUI

// A view whose left half is `left`, RGB bytes 0x20, 0x60, 0xC0, and whose right half is `right`, 0xE0, 0xA0, 0x20,
// whatever size it is given.
struct Halves: View {
    // MARK: - Property
    static let left = Color(.sRGB, red: 0x20 / 255, green: 0x60 / 255, blue: 0xC0 / 255, opacity: 1)
    static let right = Color(.sRGB, red: 0xE0 / 255, green: 0xA0 / 255, blue: 0x20 / 255, opacity: 1)

    var body: some View {
        HStack(spacing: 0) {
            Self.left
            Self.right
        }
    }

    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
