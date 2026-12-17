//
//  NotificationRecord.swift
//  NotificationsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// A notification as the center keeps it: who sent it, what it says and what a press on it runs.
struct NotificationRecord: Identifiable {
    // MARK: - Property
    let id: String
    let sender: NotificationSender
    let title: String
    let body: String
    let silent: Bool
    let press: NotificationAction
    let actions: [NotificationAction]
    // When it was posted, in milliseconds since 1970.
    let posted: Double

    // What storage keeps of it.
    var value: Value {
        var members: [String: Value] = [
            "id": .string(id),
            "mod": sender.value,
            "title": .string(title),
            "body": .string(body),
            "silent": .bool(silent),
            "actions": .array(actions.map(\.value)),
            "posted": .number(posted)
        ]
        if let command = press.command {
            members["command"] = .string(command)
            members["args"] = press.args
        }
        return .object(members)
    }

    // What a list call answers: no command and no args.
    var listed: Value {
        .object([
            "id": .string(id),
            "mod": sender.value,
            "title": .string(title),
            "body": .string(body),
            "posted": .number(posted),
            "actions": .array(actions.map { .object(["title": .string($0.title)]) })
        ])
    }

    // MARK: - Initializer
    init(
        id: String,
        sender: NotificationSender,
        title: String,
        body: String,
        silent: Bool,
        press: NotificationAction,
        actions: [NotificationAction],
        posted: Double
    ) {
        self.id = id
        self.sender = sender
        self.title = title
        self.body = body
        self.silent = silent
        self.press = press
        self.actions = actions
        self.posted = posted
    }

    // One storage kept, or nil for what is not one.
    init?(_ value: Value) {
        guard let id = value.member("id")?.string, let mod = value.member("mod") else { return nil }
        let actions: [Value] = if case let .array(all)? = value.member("actions") { all } else { [] }
        self.init(
            id: id,
            sender: NotificationSender(mod),
            title: value.member("title")?.string ?? "",
            body: value.member("body")?.string ?? "",
            silent: value.member("silent").map { if case .bool(true) = $0 { true } else { false } } ?? false,
            press: NotificationAction(value),
            actions: actions.map(NotificationAction.init),
            posted: value.member("posted")?.number ?? 0
        )
    }
}
