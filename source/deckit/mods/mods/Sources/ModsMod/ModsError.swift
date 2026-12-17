//
//  ModsError.swift
//  ModsMod
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// What Mods tells where a command or its window fails.
struct ModsError: LocalizedError {
    // MARK: - Property
    let message: String

    var errorDescription: String? { message }
}
