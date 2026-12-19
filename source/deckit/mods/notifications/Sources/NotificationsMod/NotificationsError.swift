//
//  NotificationsError.swift
//  NotificationsMod
//
//  Created by JSilver on 12/18/26.
//

import Foundation

// A refusal of the mod's, with the kind the caller reads.
struct NotificationsError: Error, CustomStringConvertible {
    // MARK: - Property
    let kind: String
    let message: String

    var description: String { message }

    // MARK: - Initializer
    init(kind: String = "FAILED", message: String) {
        self.kind = kind
        self.message = message
    }

    // MARK: - Public
    static func invalid(_ message: String) -> NotificationsError {
        NotificationsError(kind: "INVALID_ARGUMENT", message: message)
    }
}
