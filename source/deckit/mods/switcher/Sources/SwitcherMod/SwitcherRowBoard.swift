//
//  SwitcherRowBoard.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import Combine
import DeckitKit

// What the apps row draws: the apps of the switch and the one picked.
@MainActor
final class SwitcherRowBoard: ObservableObject {
    // MARK: - Property
    @Published var apps: [ShellApp] = []
    @Published var at = 0

    var onChoose: (Int) -> Void = { _ in }
    var onPoint: (Int) -> Void = { _ in }
    var onCancel: () -> Void = {}
}
