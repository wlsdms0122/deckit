//
//  SeatsBoard.swift
//  SeatsMod
//
//  Created by JSilver on 12/17/26.
//

import Observation

// The rows the Seats view shows, and what a press on one does.
@MainActor
@Observable
final class SeatsBoard {
    // MARK: - Property
    var rows: [SeatRow] = []
    @ObservationIgnored var onPress: ((SeatRow) -> Void)?

    // MARK: - Public
    func press(_ row: SeatRow) {
        onPress?(row)
    }
}
