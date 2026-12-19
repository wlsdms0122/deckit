//
//  PickList.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import Combine

// What a quick pick under test lists, the active one of it, what it picked and each change of the Command key it
// heard, held or let go; the list can change once it is shown.
@MainActor
final class PickList: ObservableObject {
    // MARK: - Property
    @Published var items: [String] = []
    @Published var text = ""
    @Published var active: String?
    var picked: [String] = []
    var commandKey: [Bool] = []
}
