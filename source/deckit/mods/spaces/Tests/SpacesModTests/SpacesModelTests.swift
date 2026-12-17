//
//  SpacesModelTests.swift
//  SpacesModTests
//
//  Created by JSilver on 12/17/26.
//

import Foundation
import Testing
import DeckitKit
@testable import SpacesMod

// The Spaces mod's model as the web mod's is checked (test/spaces-mod.js), with the same cases.
@Suite("Spaces model")
struct SpacesModelTests {
    // MARK: - Property
    private static let desktop = CGSize(width: 1280, height: 800)
    private static let seats = [Self.seat("a", "blue"), Self.seat("b", "green")]
    private static let spaces = [
        Self.space(
            "1",
            "Desktop",
            seats: ["b"],
            windows: [ShellSpaceWindow(id: 3, mod: "editor", frame: Self.frame(640, 400))]
        ),
        Self.space("2", "Work", background: "red", seats: ["a"])
    ]

    // MARK: - Public
    @Test("the shown seat is the one followed, else the first; here is its space, or the first where none is known")
    func here() {
        #expect(SpacesModel.here(Self.spaces, Self.seats) == "2")
        #expect(SpacesModel.here(Self.spaces, [Self.seats[0], Self.seat("b", "green", following: true)]) == "1")
        #expect(SpacesModel.here(Self.spaces, []) == "1")
        #expect(SpacesModel.here([], Self.seats) == nil)
    }

    @Test("the item says the name of the space here, cut to what a label holds")
    func item() {
        let long = [Self.space("1", String(repeating: "A", count: 30), seats: ["a"])]
        #expect(SpacesModel.item(Self.spaces, Self.seats) == SpacesItem(label: "Work", tone: "plain"))
        #expect(SpacesModel.item(long, Self.seats).label == String(repeating: "A", count: 23) + "…")
        #expect(SpacesModel.item(long, Self.seats).label.count == SpacesModel.letters)
    }

    @Test("outlines scale by the one factor the desktop fits the miniature by, centred")
    func outlines() {
        let far = CGRect(x: 1600, y: 0, width: 960, height: 800)
        let wide = Self.space("1", "One", windows: [ShellSpaceWindow(id: 1, mod: "m", frame: far)])
        let small = Self.space("1", "", windows: [ShellSpaceWindow(id: 1, mod: "m", frame: Self.frame(8, 8))])
        #expect(
            SpacesModel.outlines(Self.spaces[0], Self.desktop)
                == [SpacesOutline(id: 3, mod: "editor", frame: CGRect(x: 0, y: 0, width: 72, height: 45))]
        )
        #expect(
            SpacesModel.outlines(wide, CGSize(width: 2560, height: 800))
                == [SpacesOutline(id: 1, mod: "m", frame: CGRect(x: 90, y: 23, width: 54, height: 45))]
        )
        #expect(SpacesModel.outlines(small, Self.desktop).map(\.frame.size) == [CGSize(width: 12, height: 12)])
    }

    @Test("the cells are every space with its seats' colours and whether it is here, then the one that adds")
    func cells() {
        let cells = SpacesModel.cells(Self.spaces, Self.seats + [Self.seat("c", "pink")], Self.desktop)
        #expect(cells.map(\.id) == ["space 1", "space 2", SpacesModel.add])
        #expect(cells.map(\.isHere) == [false, true, false])
        #expect(cells.map(\.seats) == [["green"], ["blue"], []])
        #expect(cells.map(\.background) == [nil, "red", nil])
        #expect(cells[0].outlines.count == 1)
    }

    @Test("the map lays three cells to a row, as large as its rows and no wider than a view is")
    func size() {
        let mini = SpacesModel.miniature
        let row = mini.height + SpacesModel.nameHeight
        let edge = 2 * SpacesModel.padding
        #expect(SpacesModel.size(2) == CGSize(width: edge + 2 * mini.width + SpacesModel.gap, height: edge + row))
        #expect(
            SpacesModel.size(4)
                == CGSize(width: edge + 3 * mini.width + 2 * SpacesModel.gap, height: edge + 2 * row + SpacesModel.gap)
        )
        #expect(SpacesModel.size(3).width <= 480)
    }

    @Test("a new space is \"Space n\", n the first from one past the count that no space is named")
    func newName() {
        #expect(SpacesModel.newName(Self.spaces) == "Space 3")
        #expect(SpacesModel.newName(Self.spaces + [Self.space("3", "Space 3")]) == "Space 4")
    }

    @Test("a space moves one place along its order, and not past an end")
    func moved() {
        #expect(SpacesModel.moved(Self.spaces, "1", 1) == ["2", "1"])
        #expect(SpacesModel.moved(Self.spaces, "1", -1) == nil)
        #expect(SpacesModel.moved(Self.spaces, "9", 1) == nil)
    }

    // MARK: - Private
    private static func seat(_ id: String, _ colour: String, following: Bool = false) -> ShellSeat {
        ShellSeat(id: id, name: id, colour: colour, idle: false, following: following)
    }

    private static func space(
        _ id: String,
        _ name: String,
        background: String? = nil,
        seats: [String] = [],
        windows: [ShellSpaceWindow] = []
    ) -> ShellSpace {
        ShellSpace(id: id, name: name, background: background, seats: seats, windows: windows)
    }

    private static func frame(_ width: Double, _ height: Double) -> CGRect {
        CGRect(x: 0, y: 0, width: width, height: height)
    }
}
