//
//  NotificationsItem.swift
//  NotificationsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// What the mod sets of its item in the status bar: the record's count, none while it is empty, and the tone, which
// asks for attention while one has just arrived. Its name, icon and command stand as the manifest declares them.
struct NotificationsItem: Equatable {
    // MARK: - Property
    let count: Int?
    let tone: String

    var value: Value {
        .object([
            "count": count.map { .number(Double($0)) } ?? .null,
            "tone": .string(tone)
        ])
    }
}
