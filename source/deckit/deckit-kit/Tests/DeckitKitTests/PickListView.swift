//
//  PickListView.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
@testable import DeckitKit

// A quick pick that draws what `list` lists and tells it what it picks and the Command key it hears.
struct PickListView: View {
    // MARK: - Property
    @ObservedObject var list: PickList

    var body: some View {
        DeckitQuickPick(
            list.items,
            key: \.self,
            text: $list.text,
            active: $list.active,
            placeholder: "Switch to",
            label: { $0 },
            pick: { list.picked.append($0) },
            commandKey: { list.commandKey.append($0) }
        ) { item, _ in
            DeckitRow(item)
        }
    }
}
