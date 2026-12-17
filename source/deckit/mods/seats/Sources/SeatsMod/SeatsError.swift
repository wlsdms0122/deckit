//
//  SeatsError.swift
//  SeatsMod
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// What the Seats mod refuses or fails at, said in `message`.
struct SeatsError: LocalizedError {
    // MARK: - Property
    let message: String

    var errorDescription: String? {
        message
    }
}
