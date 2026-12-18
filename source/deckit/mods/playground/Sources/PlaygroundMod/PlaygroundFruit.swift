//
//  PlaygroundFruit.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// An item the list parts show: its `id`, its `name` and its `kind` in a quick pick.
struct PlaygroundFruit: Equatable, Identifiable, Sendable {
    // MARK: - Property
    static let all = [
        PlaygroundFruit(id: "fruit", name: "Fruit", kind: .heading),
        PlaygroundFruit(id: "apple", name: "Apple", kind: .option),
        PlaygroundFruit(id: "banana", name: "Banana", kind: .disabled),
        PlaygroundFruit(id: "cherry", name: "Cherry", kind: .option),
        PlaygroundFruit(id: "grape", name: "Grape", kind: .option),
        PlaygroundFruit(id: "lemon", name: "Lemon", kind: .option),
        PlaygroundFruit(id: "mango", name: "Mango", kind: .option),
        PlaygroundFruit(id: "peach", name: "Peach", kind: .option)
    ]

    let id: String
    let name: String
    let kind: QuickPickKind
}
