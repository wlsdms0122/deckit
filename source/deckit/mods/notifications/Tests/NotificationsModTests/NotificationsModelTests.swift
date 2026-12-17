//
//  NotificationsModelTests.swift
//  NotificationsModTests
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import Testing
import DeckitKit
@testable import NotificationsMod

// The Notifications mod's model as the web mod's is checked (test/notifications.js), with the same cases.
@Suite("Notifications model")
struct NotificationsModelTests {
    // MARK: - Property
    private static let sender = NotificationSender(id: "calendar", name: "Calendar")

    // MARK: - Public
    @Test("the item holds the count, none while empty, and attention while one rings")
    func item() {
        #expect(NotificationsModel.item(count: 0) == NotificationsItem(count: nil, tone: "plain"))
        #expect(NotificationsModel.item(count: 2, rings: true) == NotificationsItem(count: 2, tone: "attention"))
        #expect(NotificationsModel.item(count: 1).value.member("label") == nil)
    }

    @Test("one arrived when the newest now was not there before")
    func arrived() {
        #expect(NotificationsModel.arrived(before: [], now: ["a"]))
        #expect(!NotificationsModel.arrived(before: ["a"], now: ["a"]))
        #expect(!NotificationsModel.arrived(before: ["b", "a"], now: ["a"]))
        #expect(!NotificationsModel.arrived(before: ["a"], now: []))
    }

    @Test("a removed row's place goes to the row after it, or the last row where it was last")
    func activeAfterRemoving() {
        #expect(NotificationsModel.active(removing: "a", from: ["a", "b", "c"]) == "b")
        #expect(NotificationsModel.active(removing: "c", from: ["a", "b", "c"]) == "b")
        #expect(NotificationsModel.active(removing: "a", from: ["a"]) == nil)
        #expect(NotificationsModel.active(removing: "x", from: ["a"]) == nil)
    }

    @Test("a post is kept with its command, args a table")
    func posted() throws {
        let record = try Self.post(.object([
            "title": .string("Standup"),
            "command": .string("show"),
            "actions": .array([.object(["title": .string("Open"), "command": .string("open")])])
        ]))
        #expect(record.title == "Standup")
        #expect(record.press.command == "show")
        #expect(record.actions.map(\.title) == ["Open"])
        #expect(NotificationRecord(record.value)?.actions.first?.command == "open")
        #expect(NotificationsBoard.name(record) == "Standup")
    }

    @Test(
        "what a post does not take is refused",
        arguments: [
            nil,
            Value.string("x"),
            .object([:]),
            .object(["title": .number(5)]),
            .object(["title": .string("x"), "silent": .string("yes")]),
            .object(["title": .string("x"), "command": .string("")]),
            .object(["title": .string("x"), "command": .string("show"), "args": .array([.number(1)])]),
            .object(["title": .string("x"), "actions": .object([:])]),
            .object(["title": .string("x"), "actions": .array([.object(["title": .string("Open")])])]),
            .object([
                "title": .string("x"),
                "actions": .array([.object(["title": .number(5), "command": .string("o")])])
            ])
        ] as [Value?]
    )
    func refused(_ given: Value?) {
        #expect(throws: NotificationsError.self) { try Self.post(given) }
    }

    @Test("a sender is let through at most the rate within its window")
    func rate() {
        let times = [0.0, 1000, 2000]
        #expect(NotificationsModel.recent(times, at: 3000).count == NotificationsModel.rateCount)
        #expect(NotificationsModel.recent(times, at: 10_500).count < NotificationsModel.rateCount)
    }

    @Test("the views are sized to what they hold")
    func sizes() throws {
        let plain = try Self.post(.object(["title": .string("a")]))
        let full = try Self.post(.object([
            "title": .string("a"),
            "body": .string("b"),
            "actions": .array([.object(["title": .string("Open"), "command": .string("open")])])
        ]))
        #expect(NotificationsModel.guess(plain) == 36)
        #expect(abs(NotificationsModel.guess(full) - 86.85) < 0.001)
        #expect(NotificationsModel.centerSize([]) == CGSize(width: 360, height: 240))
        #expect(
            NotificationsModel.centerSize(Array(repeating: 106, count: 9))
                == CGSize(width: NotificationsModel.width, height: NotificationsModel.most)
        )
        #expect(NotificationsModel.toastsSize([36, 36]) == CGSize(width: 360, height: 84))
    }

    // MARK: - Private
    private static func post(_ given: Value?) throws -> NotificationRecord {
        try NotificationsModel.posted(given, sender: sender, id: "n", now: 0)
    }
}
