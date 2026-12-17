//
//  SeatsModelTests.swift
//  SeatsModTests
//
//  Created by JSilver on 12/17/26.
//

import Testing
import DeckitKit
@testable import SeatsMod

// The Seats mod's model as the web mod's is checked (test/seats-mod.js): its item, the seat that came, its rows and
// the view's size.
@Suite("Seats model")
struct SeatsModelTests {
    // MARK: - Property
    private static let one = [Self.seat("1", "Host")]
    private static let two = [Self.seat("1", "Host"), Self.seat("2", "Ada")]

    // MARK: - Public
    @Test("the item is there while a seat sits beside the first, in the plain tone, and not for one seat alone")
    func item() {
        #expect(SeatsModel.item(Self.one) == nil)
        let item = SeatItem(name: "Seats", icon: "users", command: "show", label: "", count: 2, tone: "plain")
        #expect(SeatsModel.item(Self.two) == item)
    }

    @Test("its count is every seat, its label the seat greeted while it sits, cut to what a label holds")
    func label() {
        let long = [Self.seat("1", "Host"), Self.seat("2", String(repeating: "A", count: 30))]
        #expect(SeatsModel.item(Self.two, greeted: "2")?.label == "Ada")
        #expect(SeatsModel.item(Self.two, greeted: "9")?.label == "")
        #expect(SeatsModel.item(long, greeted: "2")?.label == String(repeating: "A", count: 23) + "…")
        #expect(SeatsModel.item(long, greeted: "2")?.label.count == SeatsModel.letters)
        #expect(SeatsModel.item(Self.two + [Self.seat("4", "Grace")])?.count == 3)
    }

    @Test("the seat that came is the last of those that were not there")
    func came() {
        #expect(SeatsModel.came(before: Self.one, now: Self.two) == "2")
        #expect(SeatsModel.came(before: Self.two, now: Self.one) == nil)
        #expect(SeatsModel.came(before: Self.two, now: Self.two) == nil)
        #expect(SeatsModel.came(before: Self.one, now: Self.two + [Self.seat("4", "Grace")]) == "4")
    }

    @Test("the rows are every seat, each called by its name and what is so of it")
    func rows() {
        let rows = SeatsModel.rows([
            Self.seat("1", "Host"),
            Self.seat("2", "Ada", colour: "green", idle: true),
            Self.seat("4", "Grace", following: true)
        ])
        #expect(rows.map(\.key) == ["seat 1", "seat 2", "seat 4"])
        #expect(rows.map(\.says) == ["", "idle", "following"])
        #expect(rows.map(\.label) == ["Host", "Ada, idle", "Grace, following"])
        #expect(rows[1].colour == "green")
        #expect(rows[1].idle)
        #expect(rows[2].following)
        #expect(rows[0].id == "1")
    }

    @Test("the view is as high as its rows, with the room between and the padding round them")
    func size() {
        let rows = SeatsModel.rows([Self.seat("1", "Host"), Self.seat("2", "Ada"), Self.seat("4", "Grace")])
        let high = 2 * SeatsModel.padding + 3 * SeatsModel.row + 2 * SeatsModel.gap
        #expect(SeatsModel.size(rows) == SeatsSize(width: SeatsModel.width, height: high))
        #expect(SeatsModel.size([]) == SeatsSize(width: SeatsModel.width, height: 2 * SeatsModel.padding))
    }

    // MARK: - Private
    private static func seat(
        _ id: String,
        _ name: String,
        colour: String = "blue",
        idle: Bool = false,
        following: Bool = false
    ) -> ShellSeat {
        ShellSeat(id: id, name: name, colour: colour, idle: idle, following: following)
    }
}
