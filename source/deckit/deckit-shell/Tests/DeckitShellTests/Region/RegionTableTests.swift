//
//  RegionTableTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
@testable import DeckitShell

@Suite("RegionTable")
struct RegionTableTests {
    // `parent` provides `ui`; `child` and `other` name it as their view's parent, `stray` names one nobody owns.
    private static let kin: [RegionTable<Int>.Kin] = [
        .init(id: "parent", name: "Parent", provides: ["ui"], interface: nil, parent: nil),
        .init(id: "child", name: "Child", provides: [], interface: "ui", parent: "parent"),
        .init(id: "other", name: "Other", provides: [], interface: "ui", parent: "parent"),
        .init(id: "stray", name: "Stray", provides: [], interface: "ui", parent: nil)
    ]
    private static let rect = Rect(x: 10, y: 20, width: 100, height: 50)

    @Test("a parent's children are those of each interface it provides whose owner it is, in the mods' order")
    func childrenOf() {
        // Given
        var regions = RegionTable<Int>()
        regions.kin = Self.kin

        // When
        let children = regions.childrenOf("parent").mapValues { kin in kin.map(\.id) }

        // Then
        #expect(children == ["ui": ["child", "other"]])
        #expect(regions.childrenOf(nil).isEmpty)
    }

    @Test("a child placed is laid in its region's window at its rect, and in one region at a time")
    func place() throws {
        // Given
        var regions = RegionTable<Int>()
        regions.kin = Self.kin
        regions.setRect(1, 0, parent: "parent", interface: "ui", window: 7, rect: Self.rect)
        regions.setRect(1, 1, parent: "parent", interface: "ui", window: 7, rect: Self.rect)

        // When
        try regions.place(1, 0, parent: "parent", interface: "ui", child: "child")
        try regions.place(1, 1, parent: "parent", interface: "ui", child: "child")

        // Then
        let laid = regions.laidOut("parent") { _ in true }
        #expect(laid.map(\.child) == ["child"])
        #expect(laid.first?.window == 7)
        #expect(laid.first?.rect == Self.rect)
        #expect(regions.places.map(\.child) == [nil, "child"])
    }

    @Test("a place is refused for an interface not provided, a mod no child of it here, and a region of another")
    func refused() throws {
        // Given
        var regions = RegionTable<Int>()
        regions.kin = Self.kin + [.init(id: "parent", name: "", provides: ["ui", "tool"], interface: nil, parent: nil)]
        regions.kin.remove(at: 0)
        regions.setRect(1, 0, parent: "parent", interface: "ui", window: 7, rect: Self.rect)

        // Then
        #expect(throws: RegionTable<Int>.Refusal.self) {
            var regions = regions
            try regions.place(1, 0, parent: "child", interface: "ui", child: nil)
        }
        #expect(throws: RegionTable<Int>.Refusal.self) {
            var regions = regions
            try regions.place(1, 0, parent: "parent", interface: "ui", child: "stray")
        }
        #expect(throws: RegionTable<Int>.Refusal.self) {
            var regions = regions
            try regions.place(1, 0, parent: "parent", interface: "tool", child: nil)
        }
    }

    @Test("a region refuses a child of another interface of its mod's, and one placed by a provider not its owner")
    func refusedKin() {
        // Given
        var sut = RegionTable<Int>()
        sut.kin = [
            .init(id: "parent", name: "", provides: ["ui", "tool"], interface: nil, parent: nil),
            .init(id: "rival", name: "", provides: ["ui"], interface: nil, parent: nil),
            .init(id: "child", name: "", provides: [], interface: "ui", parent: "parent"),
            .init(id: "tooling", name: "", provides: [], interface: "tool", parent: "parent")
        ]

        // Then
        #expect(throws: RegionTable<Int>.Refusal.self) {
            var sut = sut
            try sut.place(1, 0, parent: "parent", interface: "ui", child: "tooling")
        }
        #expect(throws: RegionTable<Int>.Refusal.self) {
            var sut = sut
            try sut.place(2, 0, parent: "rival", interface: "ui", child: "child")
        }
    }

    @Test("a child is laid nowhere without a window, a size or leave to show, and leaves a region it is no child of")
    func laidOut() throws {
        // Given
        var regions = RegionTable<Int>()
        regions.kin = Self.kin
        try regions.place(1, 0, parent: "parent", interface: "ui", child: "child")
        #expect(regions.laidOut("parent") { _ in true }.isEmpty)
        regions.setRect(1, 0, parent: "parent", interface: "ui", window: 7, rect: Self.rect)
        #expect(regions.laidOut("parent") { _ in false }.isEmpty)

        // When
        regions.kin = Self.kin.filter { one in one.id != "child" }

        // Then
        #expect(regions.places.first?.child == nil)
        #expect(regions.laidOut("parent") { _ in true }.isEmpty)
    }

    @Test("a page's regions end with it, and one ended ends alone")
    func end() {
        // Given
        var regions = RegionTable<Int>()
        regions.kin = Self.kin
        regions.setRect(1, 0, parent: "parent", interface: "ui", window: 7, rect: Self.rect)
        regions.setRect(1, 1, parent: "parent", interface: "ui", window: 7, rect: Self.rect)
        regions.setRect(2, 0, parent: "parent", interface: "ui", window: 8, rect: Self.rect)

        // When
        let ended = regions.end(1, 1)
        let all = regions.endAll(2)
        let again = regions.end(1, 1)

        // Then
        #expect(ended && all && !again)
        #expect(regions.places.map(\.key) == [1])
    }

    @Test("a page shown is told once as it comes and once as it leaves")
    func shown() {
        // Given
        var shown = Shown<Int>()

        // When
        let first = shown.show([1, 2])
        let again = shown.show([2, 1])
        let next = shown.show([2, 3])

        // Then
        #expect(Set(first.opened) == [1, 2] && first.closed.isEmpty)
        #expect(again.opened.isEmpty && again.closed.isEmpty)
        #expect(next.opened == [3] && next.closed == [1])
    }
}
