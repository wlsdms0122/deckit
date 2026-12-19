//
//  StatusBarBoard.swift
//  StatusBarMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// What the capsule draws: the bar laid, its items by id and the fixed ids, and what a press, the menu's entry and a
// turn of the wheel over the strip do.
@MainActor
final class StatusBarBoard: ObservableObject {
    // MARK: - Property
    @Published var layout = StatusBarModel.bar([])
    @Published var items: [String: StatusBarItem] = [:]
    @Published var fixed: [String] = []
    var onPress: (StatusBarItem) -> Void = { _ in }
    var onFix: (String, Bool) -> Void = { _, _ in }
    var onTurn: (CGFloat) -> Void = { _ in }

    // MARK: - Public
    // The one entry of an item's menu: it fixes the item, or fixes it no more.
    func menu(_ id: String) -> [MenuItem] {
        let isOn = !fixed.contains(id)
        let label = isOn ? StatusBarModel.keep : StatusBarModel.keepNoMore
        return [MenuItem(label) { [weak self] in self?.onFix(id, isOn) }]
    }
}
