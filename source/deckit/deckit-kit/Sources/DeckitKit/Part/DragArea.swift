//
//  DragArea.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation
import Observation

// The one drag an area holds at a time, as the page's gesture holds one for each area: a new lift ends the one
// before at once, with nothing dropped. The zones in the area answer the place under the pointer, the smallest
// that holds the point first, then the ones around it.
@MainActor
@Observable
final class DragArea {
    // MARK: - Property
    static let space = "deckit-drag"
    private(set) var held: DragHeld?
    @ObservationIgnored private var zones: [UUID: DropZone] = [:]

    // MARK: - Public
    func lift(_ carried: DragCarried, at point: CGPoint) -> UUID {
        let id = UUID()
        held = DragHeld(id: id, carried: carried, point: point, place: place(at: point, for: carried))
        return id
    }

    func follow(_ id: UUID, to point: CGPoint) {
        guard let now = held, now.id == id else { return }
        held = DragHeld(id: id, carried: now.carried, point: point, place: place(at: point, for: now.carried))
    }

    // Drops what `id` carries on the place under `point`; on no place, or the place it stays in, it goes back.
    func drop(_ id: UUID, at point: CGPoint) {
        guard let now = held, now.id == id else { return }
        held = nil
        guard let zone = zone(at: point, for: now.carried),
              let place = zone.place(at: point, for: now.carried),
              !place.stays
        else { return }
        zone.onDrop(now.carried.payload, place)
    }

    func cancel() {
        held = nil
    }

    func carries(_ id: UUID?) -> Bool {
        id != nil && held?.id == id
    }

    func set(_ id: UUID, _ zone: DropZone) {
        zones[id] = zone
    }

    func remove(_ id: UUID) {
        zones[id] = nil
    }

    // MARK: - Private
    private func place(at point: CGPoint, for carried: DragCarried) -> DropPlace? {
        zone(at: point, for: carried)?.place(at: point, for: carried)
    }

    private func zone(at point: CGPoint, for carried: DragCarried) -> DropZone? {
        zones.values
            .sorted { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
            .first { $0.place(at: point, for: carried) != nil }
    }
}
