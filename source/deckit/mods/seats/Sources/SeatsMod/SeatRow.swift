//
//  SeatRow.swift
//  SeatsMod
//
//  Created by JSilver on 12/17/26.
//

// A row of the Seats view, a seat's: `says` is the seat's state that follows the name, and `label` what the row is
// called.
struct SeatRow: Equatable {
    // MARK: - Property
    let key: String
    let id: String
    let name: String
    let colour: String
    let idle: Bool
    let following: Bool
    let says: String
    let label: String
}
