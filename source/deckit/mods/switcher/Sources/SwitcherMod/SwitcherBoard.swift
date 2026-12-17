//
//  SwitcherBoard.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import Combine
import DeckitKit

// What the main window draws: its rows, the query, the active row and the card's height.
@MainActor
final class SwitcherBoard: ObservableObject {
    // MARK: - Property
    @Published var items: [SwitcherItem] = []
    @Published var text = ""
    @Published var active: String?

    var onQuery: (String) -> Void = { _ in }
    var onPick: (SwitcherItem) -> Void = { _ in }
    var onQuit: (SwitcherItem) -> Void = { _ in }
    var onHeight: (Double) -> Void = { _ in }
    var onClose: () -> Void = {}
}
