//
//  SpacesCell.swift
//  SpacesMod
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// A cell of the map: a space with its seats' colours and its windows' outlines, or the one that adds (`space` nil).
struct SpacesCell: Equatable, Identifiable {
    // MARK: - Property
    static let add = SpacesCell(
        id: SpacesModel.add,
        space: nil,
        name: "Add Space",
        background: nil,
        isHere: false,
        seats: [],
        outlines: []
    )

    let id: String
    let space: String?
    let name: String
    let background: String?
    let isHere: Bool
    let seats: [String]
    let outlines: [SpacesOutline]
}
