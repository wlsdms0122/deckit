//
//  HeldBox.swift
//  DeckitApp
//
//  Created by JSilver on 12/14/26.
//

import Foundation

// A message box of the machine's, held unshown until it is answered: its message, its buttons, and the index of the
// button it is answered with where it is put away.
struct HeldBox: Identifiable, Sendable {
    // MARK: - Property
    let id = UUID()
    let message: String
    let buttons: [String]
    let cancel: Int
}
