//
//  LevelsTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
@testable import DeckitShell

// The stage's levels, from cli/test/desktop.js's levelChecks: each `#expect` one of its checks on the same inputs,
// named as it.
@Suite("Levels")
struct LevelsTests {
    private struct Layer: LevelLayer, Equatable {
        var page: String?
        var material: String?
        var input: [Rect]?
    }

    // MARK: - Property
    private let parts: [Level: [Layer]] = [
        .cursors: [Layer(page: "cursors", input: [])],
        .views: [Layer(page: "view")],
        .panels: [Layer(page: "panel"), Layer(page: "child", input: [Rect(x: 1, y: 1, width: 2, height: 2)])],
        .desktop: [Layer(page: "desktop", input: [Rect(x: 0, y: 0, width: 9, height: 3)])],
        .glass: [Layer(material: "popover")],
        .windows: [Layer(page: "frame"), Layer(page: "content"), Layer(page: "buttons")],
        .backdrop: [Layer(page: "backdrop")],
        .pages: [Layer(page: "mod", input: [])]
    ]

    // MARK: - Test
    @Test("the stage's levels, what lies under and over the pages' overlays, and a level held")
    func levels() throws {
        // Given
        let named = { (layers: [Layer]) in layers.map { $0.page ?? "" }.joined(separator: ",") }

        // When, then
        #expect(
            Level.allCases.map(\.rawValue).joined(separator: ",")
                == "pages,backdrop,windows,glass,desktop,panels,views,overlays,cursors",
            Comment(
                rawValue: "the stage's levels are, from the bottom, the mods' pages, the backdrop, the windows, the "
                    + "glass, the desktop's page, the panel windows at an edge, those under an anchor, the pages' "
                    + "overlays and the cursors"
            )
        )
        #expect(
            try named(Levels.under(parts)) == "mod,backdrop,frame,content,buttons,,desktop,panel,child,view"
                && Levels.under(parts)[5] == parts[.glass]![0] && named(Levels.over(parts)) == "cursors"
                && Levels.over(parts)[0] == parts[.cursors]![0],
            Comment(
                rawValue: "what lies under the pages' overlays is each level under them in order, a level's own layers "
                    + "as given, and what lies over them is the cursors"
            )
        )
        // A part that is no level is no Level; the overlays are one that is given as no part.
        let wrong: [Level: [Layer]] = [.overlays: []]
        let asks: [() throws -> Void] = [
            { _ = try Levels.under(wrong) },
            { _ = try Levels.over(wrong) },
            { _ = try Levels.heldAt(wrong, level: .desktop, rect: Rect(x: 0, y: 0, width: 0, height: 0)) },
            { _ = try Levels.heldAt(parts, level: .overlays, rect: Rect(x: 0, y: 0, width: 0, height: 0)) }
        ]
        #expect(
            try named(Levels.under([.desktop: parts[.desktop]!])) == "desktop"
                && Levels.over([.desktop: parts[.desktop]!]).isEmpty
                && asks.allSatisfy { asked in (try? asked()) == nil },
            "a level left out lays nothing, and a part that is no level, or the overlays, is refused"
        )
        let full = Rect(x: 0, y: 0, width: 9, height: 9)
        let held = try Levels.heldAt(parts, level: .desktop, rect: full)
        #expect(
            try (Levels.under(held) + Levels.over(held)).map(\.input)
                == [[], nil, nil, nil, nil, nil, [full], [], [], [], []]
                && held[.windows] == parts[.windows]
                && parts[.desktop]![0].input == [Rect(x: 0, y: 0, width: 9, height: 3)],
            Comment(
                rawValue: "a level held takes the pointer over the whole rect, every level over it nowhere, those "
                    + "under it as they did"
            )
        )
    }
}
