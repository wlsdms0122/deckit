//
//  SettingsBoard.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// What Settings' window draws: the section scrolled to, each section's state, and a toast.
@MainActor
final class SettingsBoard: ObservableObject {
    // MARK: - Property
    @Published var current = SettingsSection.mods.rawValue
    @Published var general = GeneralFonts(families: [], text: nil, size: 13)
    @Published var toast: String?
    // Heard as the person sets the fonts in the General section.
    var onFonts: (TextFonts) -> Void = { _ in }
}
