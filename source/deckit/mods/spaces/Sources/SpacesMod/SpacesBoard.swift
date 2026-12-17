//
//  SpacesBoard.swift
//  SpacesMod
//
//  Created by JSilver on 12/17/26.
//

import Observation
import DeckitKit

// What the map shows, and what its presses do, which the screen sets.
@MainActor
@Observable
final class SpacesBoard {
    // MARK: - Property
    var cells: [SpacesCell] = []
    // Each app's icon by its mod's id.
    var icons: [String: String] = [:]
    var active: String?
    // The cell whose name is being edited.
    var editing: String?
    @ObservationIgnored var onGo: (String) -> Void = { _ in }
    @ObservationIgnored var onAdd: () -> Void = {}
    @ObservationIgnored var onRename: (String, String) -> Void = { _, _ in }
    @ObservationIgnored var onMenu: (SpacesCell) -> [MenuItem] = { _ in [] }
    @ObservationIgnored var onMove: (Int, String) -> Void = { _, _ in }

    // MARK: - Public
    // A press on a miniature goes there; one on the last cell adds a space.
    func choose(_ cell: SpacesCell) {
        if let space = cell.space {
            onGo(space)
        } else {
            onAdd()
        }
    }
}
