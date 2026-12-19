//
//  NotificationSender.swift
//  NotificationsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// The mod a notification came from.
struct NotificationSender: Equatable {
    // MARK: - Property
    let id: String
    let name: String

    var value: Value {
        .object(["id": .string(id), "name": .string(name)])
    }

    // MARK: - Initializer
    init(id: String, name: String) {
        self.id = id
        self.name = name
    }

    init(_ value: Value) {
        self.init(id: value.member("id")?.string ?? "", name: value.member("name")?.string ?? "")
    }
}
