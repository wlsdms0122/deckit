//
//  StatusBarModelTests.swift
//  StatusBarModTests
//
//  Created by JSilver on 12/18/26.
//

import CoreGraphics
import Testing
import DeckitKit
@testable import StatusBarMod

@Suite("Status Bar model")
struct StatusBarModelTests {
    // MARK: - Property
    private let bare = StatusBarDeclared(name: "Clock", icon: nil, command: nil)

    // MARK: - Public
    @Test("a declared item is taken with what it does not say filled in, and one of another shape is not there")
    func declared() {
        // When
        let full = StatusBarModel.declared(.object([
            "name": .string("Seats"),
            "icon": .string("users"),
            "command": .string("show")
        ]))
        let other: [Value] = [
            .null,
            .array([]),
            .object([:]),
            .object(["name": .string("")]),
            .object(["name": .string(String(repeating: "x", count: 65))]),
            .object(["name": .string("A"), "icon": .number(7)]),
            .object(["name": .string("A"), "icon": .string("a b")]),
            .object(["name": .string("A"), "command": .string("a.b")]),
            .object(["name": .string("A"), "label": .string("now")])
        ]
        // Then
        #expect(full == StatusBarDeclared(name: "Seats", icon: "users", command: "show"))
        #expect(StatusBarModel.declared(.object(["name": .string("Clock")])) == bare)
        #expect(other.allSatisfy { StatusBarModel.declared($0) == nil })
    }

    @Test("a set is taken with what it leaves out none, and a declared one sets what changes of it")
    func held() {
        // When
        let set = StatusBarModel.held(.object([
            "name": .string("Star"),
            "icon": .string("star"),
            "count": .number(2),
            "command": .string("open")
        ]))
        let changed = StatusBarModel.held(
            .object(["label": .string("Sun 3:04 PM"), "tone": .string("attention")]),
            declared: bare
        )
        // Then
        #expect(set == StatusBarHeld(
            declared: StatusBarDeclared(name: "Star", icon: "star", command: "open"),
            label: "",
            count: 2,
            tone: .plain
        ))
        #expect(changed == StatusBarHeld(declared: bare, label: "Sun 3:04 PM", count: nil, tone: .attention))
        #expect(StatusBarModel.rest(of: bare) == StatusBarHeld(declared: bare, label: "", count: nil, tone: .plain))
    }

    @Test("an item of another shape is refused, as is a declared one that sets what it declared")
    func refused() {
        // When
        let alone: [Value] = [
            .null,
            .object(["icon": .string("star")]),
            .object(["name": .string("A"), "count": .number(-1)]),
            .object(["name": .string("A"), "count": .number(1.5)]),
            .object(["name": .string("A"), "tone": .string("loud")]),
            .object(["name": .string("A"), "label": .string(String(repeating: "x", count: 25))]),
            .object(["name": .string("A"), "label": .number(7)]),
            .object(["name": .string("A"), "fixed": .bool(true)])
        ]
        let declared: [Value] = [
            .object(["name": .string("Other")]),
            .object(["icon": .string("star")]),
            .object(["command": .string("open")])
        ]
        // Then
        #expect(alone.allSatisfy { StatusBarModel.held($0) == nil })
        #expect(declared.allSatisfy { StatusBarModel.held($0, declared: bare) == nil })
    }

    @Test("the kept order keeps one whose item went where it was, and one that is new comes last, once")
    func order() {
        // When
        let order = StatusBarModel.order(["seats", "bell", "star"], with: ["new", "star", "seats", "new"])
        // Then
        #expect(order == ["seats", "bell", "star", "new"])
    }

    @Test("an item is called by its name, what its label says, its count and its attention")
    func title() {
        // When
        let called = [
            StatusBarItem(id: "c", name: "Clock"),
            StatusBarItem(id: "s", name: "Seats", count: 2),
            StatusBarItem(id: "s", name: "Seats", count: 250, tone: .attention),
            StatusBarItem(id: "c", name: "Clock", label: "Mon 10:42"),
            StatusBarItem(id: "s", name: "Seats", label: "Ada", count: 2, tone: .attention)
        ].map(\.title)
        // Then
        #expect(called == [
            "Clock",
            "Seats, 2",
            "Seats, 99+, attention",
            "Clock, Mon 10:42",
            "Seats, Ada, 2, attention"
        ])
    }

    @Test("a glyph is 32 wide, a count adds its text's width and a label its own, measured or not")
    func width() {
        // Given
        let long = String(repeating: "x", count: 24)
        let items = [
            StatusBarItem(id: "a", name: "a", icon: "bell"),
            StatusBarItem(id: "b", name: "b", icon: "bell", count: 7),
            StatusBarItem(id: "c", name: "c", icon: "bell", count: 250),
            StatusBarItem(id: "d", name: "d", label: "abcd"),
            StatusBarItem(id: "e", name: "e", icon: "bell", label: long),
            StatusBarItem(id: "f", name: "f", label: long, count: 250)
        ]
        // When
        let widths = items.map { StatusBarModel.width(of: $0, widths: [long: 900, "99+": 25]) }
        // Then
        #expect(widths == [32, 43, 61, 44, 936, 945])
    }

    @Test("the fixed item stands at the right end, the others from the right of a strip left of it, 4 apart")
    func bar() {
        // Given
        let clock = StatusBarItem(id: "clock", name: "clock", label: "Sun 3:04 PM")
        let bell = StatusBarItem(id: "bell", name: "bell", icon: "bell")
        let seats = StatusBarItem(id: "seats", name: "seats", icon: "users", count: 2)
        let measured: [String: CGFloat] = ["Sun 3:04 PM": 80]
        // When
        let bar = StatusBarModel.bar([clock, bell, seats], widths: measured, fixed: ["clock"])
        let listed = StatusBarModel.bar([clock, bell, seats], widths: measured, fixed: ["gone", "seats", "clock"])
        // Then
        #expect(bar.width == 183 && bar.height == 28 && bar.scroll == 0 && bar.most == 0)
        #expect(bar.fixed == Self.rect(85, 96) && bar.scrolled == Self.rect(2, 79) && bar.extent == 79)
        #expect(bar.items == [
            StatusBarLaidItem(id: "clock", region: .fixed, at: Self.at(0, 96), rect: Self.rect(85, 96)),
            StatusBarLaidItem(id: "bell", region: .scrolled, at: Self.at(47, 32), rect: Self.rect(49, 32)),
            StatusBarLaidItem(id: "seats", region: .scrolled, at: Self.at(0, 43), rect: Self.rect(2, 43))
        ])
        #expect(listed.items.map { "\($0.id) \($0.region.rawValue) \(Int($0.rect?.minX ?? -1))" } == [
            "seats fixed 138",
            "clock fixed 38",
            "bell scrolled 2"
        ])
    }

    @Test("a context press on an item opens one entry under the capsule that fixes it, or fixes it no more")
    func menu() {
        // Given
        let bell = StatusBarItem(id: "bell", name: "bell", icon: "bell")
        let star = StatusBarItem(id: "star", name: "star", icon: "star")
        let bar = StatusBarModel.bar([bell, star], fixed: ["bell"])
        // When
        let loose = StatusBarModel.menu(bar, fixed: ["bell"], at: CGPoint(x: 10, y: 10))
        let held = StatusBarModel.menu(bar, fixed: ["bell"], at: CGPoint(x: bar.width - 10, y: 10))
        let none = StatusBarModel.menu(bar, fixed: ["bell"], at: CGPoint(x: 10, y: 27))
        // Then
        #expect(loose == StatusBarMenu(id: "star", label: "Keep in Bar", isOn: true, point: CGPoint(x: 2, y: 32)))
        #expect(held?.label == "Don't Keep in Bar" && held?.isOn == false && none == nil)
        #expect(StatusBarModel.fixed(["bell"], id: "star", on: true) == ["bell", "star"])
        #expect(StatusBarModel.fixed(["bell", "star"], id: "bell", on: false) == ["star"])
    }

    // MARK: - Private
    private static func rect(_ x: CGFloat, _ width: CGFloat) -> CGRect {
        CGRect(x: x, y: 2, width: width, height: 24)
    }

    private static func at(_ x: CGFloat, _ width: CGFloat) -> CGRect {
        CGRect(x: x, y: 0, width: width, height: 24)
    }
}
