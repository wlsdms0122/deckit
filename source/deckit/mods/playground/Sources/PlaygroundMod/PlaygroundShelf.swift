//
//  PlaygroundShelf.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

// A group of the list with the parts found in it.
struct PlaygroundShelf: Equatable, Identifiable, Sendable {
    // MARK: - Property
    let group: PlaygroundGroup
    let parts: [PlaygroundPart]

    var id: String { group.rawValue }
}
