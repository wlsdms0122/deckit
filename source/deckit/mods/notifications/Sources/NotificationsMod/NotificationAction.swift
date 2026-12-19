//
//  NotificationAction.swift
//  NotificationsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// A command a press runs on a notification's sender, or one of its actions, with its title.
struct NotificationAction {
    // MARK: - Property
    let title: String
    let command: String?
    let args: Value

    var value: Value {
        var members: [String: Value] = ["title": .string(title)]
        if let command {
            members["command"] = .string(command)
            members["args"] = args
        }
        return .object(members)
    }

    // MARK: - Initializer
    init(title: String, command: String?, args: Value = .null) {
        self.title = title
        self.command = command
        self.args = switch (command, args) {
        case (nil, _): .null
        case (_, .null): .object([:])
        default: args
        }
    }

    init(_ value: Value) {
        self.init(
            title: value.member("title")?.string ?? "",
            command: value.member("command")?.string,
            args: value.member("args") ?? .null
        )
    }
}
