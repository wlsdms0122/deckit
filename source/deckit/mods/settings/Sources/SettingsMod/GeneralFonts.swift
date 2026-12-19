//
//  GeneralFonts.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// What the General section shows: the faces installed to choose from and the font and size kept, the size the one
// text is in now where none was chosen.
struct GeneralFonts: Equatable, Sendable {
    // MARK: - Property
    static let defaultChoice = "default"
    // The sizes `shell.fonts.set` takes.
    static let sizes: ClosedRange<Double> = 11...22

    let families: [String]
    let text: String?
    let size: Double

    // The choices of the font: Default, each face installed, and a face kept that is not among them (one chosen on
    // another machine) labeled so it does not read as nothing chosen.
    var choices: [PartChoice<String>] {
        let installed = families.map { PartChoice($0, label: $0) }
        let all = [PartChoice(Self.defaultChoice, label: "Default")] + installed
        guard let text, !families.contains(text) else { return all }
        return all + [PartChoice(text, label: "\(text) (not available)")]
    }

    var chosen: String { text ?? Self.defaultChoice }

    // MARK: - Initializer
    init(families: [String], text: String?, size: Double) {
        self.families = families
        self.text = text
        self.size = size
    }

    // MARK: - Public
    // The fonts to set as the font is chosen `choice`, the size as it is; Default leaves the font to the app.
    func choosing(text choice: String) -> TextFonts {
        TextFonts(text: choice == Self.defaultChoice ? nil : choice, size: size)
    }

    // The fonts to set as the size is chosen `size`, kept in the sizes taken, the font as it is.
    func choosing(size: Double) -> TextFonts {
        TextFonts(text: text, size: min(max(size, Self.sizes.lowerBound), Self.sizes.upperBound))
    }
}
