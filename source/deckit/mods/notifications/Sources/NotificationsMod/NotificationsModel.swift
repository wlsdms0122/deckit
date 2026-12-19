//
//  NotificationsModel.swift
//  NotificationsMod
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import DeckitKit

// The Notifications mod as plain data, ported from the web mod's models (src/item/model, src/screen/model) and the
// center's checks of what a sender posts (src/center/center.js).
enum NotificationsModel {
    static let interface = "deckit/notifications"
    static let bar = "status-bar/items"
    static let commands = "deckit/commands"
    static let key = "notifications"
    // How many the record keeps, how many a sender is shown within a window of milliseconds, and how many toasts.
    static let keep = 100
    static let rateCount = 3
    static let rateWithin = 10_000.0
    static let toasts = 3
    // How long the item asks for attention once one arrived, and a toast with no actions stays, in milliseconds.
    static let rings = 4000
    static let stays = 6000
    // How far a toast slides as it comes and goes.
    static let slide = 16.0
    // The views' measures.
    static let width = 360.0
    static let gap = 4.0
    static let room = 4.0
    static let inset = 8.0
    static let head = 32.0
    static let empty = 196.0
    static let most = 560.0
    // An item's measures as the page draws it: its title's line, its words' gap, the room above its actions and the
    // close button's room at its trailing edge; an item is its inset about its title, and below it a line of body and
    // a line of actions where it has them.
    static let titleHeight = 20.0
    static let wordsGap = 2.0
    static let actionsRoom = 4.0
    static let closeRoom = 36.0
    static let closeInset = 6.0
    static let actionsGap = 6.0
    static let actionHeight = 24.0
    static let plainHeight = 2 * inset + titleHeight
    static let bodyHeight = wordsGap + DeckitToken.body.lineHeight
    static let actionsHeight = wordsGap + actionsRoom + actionHeight

    static func item(count: Int, rings: Bool = false) -> NotificationsItem {
        NotificationsItem(count: count > 0 ? count : nil, tone: rings ? "attention" : "plain")
    }

    // Whether one arrived between two readings of the record, each the ids newest first.
    static func arrived(before: [String], now: [String]) -> Bool {
        guard let newest = now.first else { return false }
        return !before.contains(newest)
    }

    // The row active once `removed` is taken from the rows `ids`: the one that comes to its place, the last where it
    // was last, none where none is left.
    static func active(removing removed: String, from ids: [String]) -> String? {
        guard let place = ids.firstIndex(of: removed) else { return nil }
        let left = ids.filter { $0 != removed }
        return left.isEmpty ? nil : left[min(place, left.count - 1)]
    }

    // A notification's height as a row or a toast.
    static func guess(_ record: NotificationRecord) -> Double {
        plainHeight + (record.body.isEmpty ? 0 : bodyHeight) + (record.actions.isEmpty ? 0 : actionsHeight)
    }

    static func centerSize(_ rows: [Double]) -> CGSize {
        let body = rows.isEmpty ? empty : stacked(rows)
        return CGSize(width: width, height: min(most, (2 * room + head + gap + body).rounded(.up)))
    }

    static func toastsSize(_ items: [Double]) -> CGSize {
        CGSize(width: width, height: (2 * room + stacked(items)).rounded(.up))
    }

    // The times a sender was shown that are within the window at `now`; one more is let through while they are
    // fewer than the rate's count.
    static func recent(_ times: [Double], at now: Double) -> [Double] {
        times.filter { now - $0 < rateWithin }
    }

    // The notification a sender posts, or the refusal of what is not one.
    static func posted(
        _ given: Value?,
        sender: NotificationSender,
        id: String,
        now: Double
    ) throws -> NotificationRecord {
        guard case let .object(members)? = given else {
            throw NotificationsError.invalid("post takes (notification), a table")
        }
        let title = members["title"] ?? .string("")
        let body = members["body"] ?? .string("")
        guard let titleText = title.string, let bodyText = body.string, !(titleText.isEmpty && bodyText.isEmpty) else {
            throw NotificationsError.invalid("post takes { title, body }, text, one of them not empty")
        }
        let silent: Bool
        switch members["silent"] ?? .bool(false) {
        case let .bool(value): silent = value
        default: throw NotificationsError.invalid("silent is a boolean")
        }
        guard let press = runs(members) else {
            throw NotificationsError.invalid("a command is the id of one of the sender's, args a table")
        }
        let actions = try actionsOf(members["actions"] ?? .array([]))
        return NotificationRecord(
            id: id,
            sender: sender,
            title: titleText,
            body: bodyText,
            silent: silent,
            press: press,
            actions: actions,
            posted: now
        )
    }

    private static func stacked(_ heights: [Double]) -> Double {
        heights.reduce(0, +) + Double(max(0, heights.count - 1)) * gap
    }

    // What a press runs, or nil for a command or args of another type.
    private static func runs(_ members: [String: Value], title: String = "") -> NotificationAction? {
        let command: String?
        switch members["command"] ?? .null {
        case .null: command = nil
        case let .string(text) where !text.isEmpty: command = text
        default: return nil
        }
        switch members["args"] ?? .null {
        case .null, .object: return NotificationAction(title: title, command: command, args: members["args"] ?? .null)
        default: return nil
        }
    }

    private static func actionsOf(_ given: Value) throws -> [NotificationAction] {
        let refused = NotificationsError.invalid(
            "actions are [{ title, command, args }], a title and a command not empty"
        )
        guard case let .array(all) = given else { throw refused }
        return try all.map { each in
            guard case let .object(members) = each,
                  let title = members["title"]?.string, !title.isEmpty,
                  let action = runs(members, title: title), action.command != nil
            else { throw refused }
            return action
        }
    }
}
