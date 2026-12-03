//
//  LayoutTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Testing
@testable import DeckitShell

// Where windows go and the parts of their frames, from cli/test/desktop.js: each `#expect` one of its checks on the
// same inputs, named as it.
@Suite("Layout")
struct LayoutTests {
    // MARK: - Property
    // A desktop under a 40 px strip.
    private let desktop = Layout.desktopOf(Rect(x: 0, y: 0, width: 1000, height: 700), strip: 40)
    // The tile area of the tiling checks.
    private let area = Rect(x: 6, y: 28, width: 1195, height: 773)

    // MARK: - Test
    @Test("where windows go, on a desktop under a 40 px strip")
    func placing() {
        // Given
        let size = Size(width: 400, height: 300)
        let further = Layout.desktopOf(Rect(x: 0, y: 500, width: 1280, height: 800), strip: 28)

        // When, then
        #expect(
            desktop == Rect(x: 0, y: 40, width: 1000, height: 660),
            "the desktop is the stage under the host's strip"
        )
        let sizes = [
            Layout.sizedIn(
                Rect(x: 100, y: 300, width: 200, height: 200),
                size: Size(width: 300.5, height: 250),
                desktop: further,
                bar: 28
            ),
            Layout.sizedIn(
                Rect(x: 100, y: 700, width: 200, height: 200),
                size: Size(width: 300, height: 250),
                desktop: further,
                bar: 28
            )
        ]
        #expect(
            sizes == [Rect(x: 100, y: 536, width: 300.5, height: 250), Rect(x: 100, y: 700, width: 300, height: 250)],
            "a mod's resize keeps the top left, brought into reach of the desktop, its size as given"
        )
        let centred = Layout.placed(size: size, desktop: desktop)
        let cascaded = Layout.placed(size: size, after: Rect(x: 100, y: 100, size: size), desktop: desktop)
        let wrapped = Layout.placed(size: size, after: Rect(x: 590, y: 380, size: size), desktop: desktop)
        #expect(
            centred == Rect(x: 300, y: 160, width: 400, height: 300) && cascaded.x == 124 && cascaded.y == 124
                && wrapped.x == 24 && wrapped.y == 64,
            Comment(
                rawValue: "a new window opens centred, or cascaded from the key window, back at the top left where "
                    + "that leaves no room"
            )
        )
        let restored = Layout.placed(size: size, restored: Rect(x: 2000, y: -50, size: size), desktop: desktop)
        #expect(
            restored.x == 936 && restored.y == 48 && restored.width == 400,
            "a frame restored is kept where its title bar can be reached"
        )
        let fromLeft = Layout.resized(
            Rect(x: 100, y: 100, width: 300, height: 200),
            edge: .topLeft,
            dx: 250,
            dy: -20,
            minimum: Size(width: 100, height: 50)
        )
        #expect(
            fromLeft == Rect(x: 300, y: 80, width: 100, height: 220),
            "a resize from the top left moves those sides, the others staying put at the minimum"
        )
        let draggedUp = Layout.underBar(Rect(x: 100, y: 10, width: 300, height: 200), desktop: desktop, moved: true)
        let toppedUp = Layout.underBar(Rect(x: 100, y: 10, width: 300, height: 200), desktop: desktop, moved: false)
        #expect(
            draggedUp == Rect(x: 100, y: 48, width: 300, height: 200)
                && toppedUp == Rect(x: 100, y: 48, width: 300, height: 162),
            Comment(
                rawValue: "a drag as it goes leaves a window's top a side's reach under the host's strip: a move stops "
                    + "there, a top edge too"
            )
        )
        #expect(
            Layout.minimumOf(Size(width: 10, height: 0)).width == Layout.minimum.width
                && Layout.minimumOf(Size(width: 500, height: 400)).height == 400,
            "a window's minimum is at least its title bar and buttons"
        )
        let whole = Layout.placed(size: Size(width: 1000, height: 300), desktop: desktop)
        #expect(
            whole.x == desktop.x && whole.width == desktop.width,
            "a window placed is placed across the whole desktop, from its left edge"
        )
        #expect(
            Layout.tiledIn(Rect(x: 0, y: 28, width: 1000, height: 700)) == Rect(x: 8, y: 36, width: 984, height: 684),
            "tiled or zoomed, a window leaves a side's reach along each side of the desktop"
        )
    }

    @Test("the parts of a window's frame, its handles and its title bar")
    func frame() {
        // Given
        let parts = Layout.partsOf(Rect(x: 100, y: 100, width: 300, height: 200))
        let right = parts.edges.first { $0.edge == .right }!.rect
        // 3 left of the top right corner's point and 6 above it: in the top side's reach and in the corner's square.
        let corner = parts.edges.first { $0.rect.contains(Point(x: 345, y: 42)) }
        let sized = Size(width: 300, height: 200)
        let outline = Layout.outlineOf(sized)
        let quarter = (outline.length - 2 * (268 + 168)) / 4
        let along = { (edge: Layout.Edge, x: Double, y: Double) in
            Layout.alongOf(sized, edge: edge, point: Point(x: x, y: y))
        }
        let near = { (one: Double, other: Double) in abs(one - other) < 1e-9 }

        // When, then
        #expect(
            parts.rect.x == 100 - Layout.shadow && parts.rect.width == 300 + 2 * Layout.shadow && parts.edges.count == 8
                && right.x == Layout.shadow + 300 && right.width == 8 && corner?.edge == .topRight
                && corner?.rect.width == 24,
            Comment(
                rawValue: "a frame's surface takes the window and its shadow, its sides' reaches 8 outside the window, "
                    + "a corner's the square 24 about its point, which wins over a side"
            )
        )
        #expect(
            outline.path.hasPrefix("M16 6h268a10 10 0 0 1 10 10v168") && near(quarter, Double.pi * 10 / 2)
                && along(.top, 100, -4) == 84 && along(.top, 2, -4) == 0
                && near(along(.right, 304, 50), 268 + quarter + 34)
                && near(along(.bottom, 100, 204), 268 + 168 + 2 * quarter + 184)
                && near(along(.left, -4, 190), 2 * 268 + 168 + 3 * quarter)
                && near(along(.topLeft, -2, -2), outline.length - quarter / 2),
            Comment(
                rawValue: "a window's handles run along its outline 6 in from it, round by 10 at a corner: abreast of "
                    + "the pointer on a side, kept on the side's straight part, and at the middle of a corner's "
                    + "rounding"
            )
        )
        let bar = Layout.defaultBar
        let close = Layout.buttonsOf(bar)[0].rect
        #expect(
            bar.height == 48 && close.x == 18 && close.y == 18 && bar.areaX == 78 && Layout.minimum.width == 120,
            "a window's buttons stand centred on its 48 bar, as far in as down, its title bar area 78 in"
        )
        let tall = Layout.Bar(height: 64)
        let moved = Layout.Bar(origin: (30, 400))
        let wide = Layout.minimumOf(bar: Layout.Bar(origin: (200, nil)))
        #expect(
            tall.y == 26 && tall.x == 18 && Layout.minimumOf(bar: tall).height == 64 && moved.x == 30 && moved.y == 36
                && moved.areaX == 90 && wide.width == 302,
            Comment(
                rawValue: "a taller bar keeps its buttons centred; an origin moves them and the area, one past the "
                    + "bar's bottom stands there"
            )
        )
        let titled = Layout.Bar(style: .titled)
        #expect(
            Layout.guideOf(titled) == nil
                && Layout.guideOf(Layout.Bar(style: .unified)) == Layout.Guide(height: 48, controlsWidth: 78)
                && Layout.contentOf(Rect(x: 0, y: 0, width: 100, height: 200), bar: titled).y == 48
                && Layout.framedSize(Size(width: 520, height: 700), bar: titled).height == 748,
            "a titled window tells its content no bar and lays it below its own; a unified one tells its bar"
        )
    }

    @Test("the room a panel window has in the bar")
    func rooms() {
        // When
        let wider = Layout.roomsIn(
            [Size(width: 300, height: 200), Size(width: 900, height: 20)],
            width: 800,
            bar: 28,
            controls: 70
        )

        // Then
        #expect(
            wider == [Size(width: 0, height: 28), Size(width: 406, height: 28)],
            Comment(
                rawValue: "a panel window in the bar is told its room there, the bar past the host's controls less 8 "
                    + "at each end and what the other panel windows in it take, none where they take it all"
            )
        )
    }

    @Test("the tiles, where a drag let go takes one, and where a hand's move or resize lands")
    func tiling() {
        // Given
        let tiles = Dictionary(uniqueKeysWithValues: Layout.Tile.allCases.map { ($0, Layout.tileOf($0, area: area)) })
        let drops: [(Point, Layout.Tile?)] = [
            (Point(x: 6, y: 400), .left),
            (Point(x: -40, y: 400), .left),
            (Point(x: 1200, y: 400), .right),
            (Point(x: 8, y: 40), .topLeft),
            (Point(x: 1199, y: 790), .bottomRight),
            (Point(x: 600, y: 28), .fill),
            (Point(x: 600, y: 10), .fill),
            (Point(x: 30, y: 400), nil),
            (Point(x: 600, y: 60), nil)
        ]
        let all: Set<Layout.Side> = [.top, .bottom, .left, .right]
        let other = Rect(x: 400, y: 100, width: 300, height: 300)
        let snapped = { (frame: Rect, sides: Set<Layout.Side>, others: [Rect]) in
            Layout.snapped(frame, sides: sides, others: others, area: area)
        }

        // When, then
        #expect(
            Layout.reach == 8 && tiles[.left] == Rect(x: 6, y: 28, width: 594, height: 773)
                && tiles[.right] == Rect(x: 608, y: 28, width: 593, height: 773)
                && tiles[.topLeft] == Rect(x: 6, y: 28, width: 594, height: 383)
                && tiles[.bottomRight] == Rect(x: 608, y: 419, width: 593, height: 382)
                && tiles[.topRight]!.x == tiles[.right]!.x
                && tiles[.bottomLeft]!.y + tiles[.bottomLeft]!.height == area.y + area.height
                && tiles[.fill] == area,
            Comment(
                rawValue: "the halves and the quarters stand Layout.reach apart, the left and top taking half of what "
                    + "the gap leaves rounded, the rest the other, and the whole tile is the tile area"
            )
        )
        #expect(
            drops.allSatisfy { point, tile in Layout.dropAt(point, area: area) == tile },
            Comment(
                rawValue: "a drag let go with the pointer at the tile area's left or right side, or past it, takes "
                    + "that half, at a corner along it that quarter, at its top the whole of it, and anywhere else none"
            )
        )
        let near = snapped(Rect(x: 95, y: 150, width: 300, height: 200), all, [other])
        let far = snapped(Rect(x: 80, y: 150, width: 300, height: 200), all, [other])
        let overlap = snapped(Rect(x: 98, y: 150, width: 300, height: 200), all, [other])
        #expect(
            Layout.snap == 8 && near.x == 92 && overlap.x == 92 && far.x == 80 && near.y == 150,
            Comment(
                rawValue: "a window moved within Layout.snap of the line Layout.reach out from a neighbour's facing "
                    + "edge lands on it, from either side, and further away it follows as it is"
            )
        )
        let aligned = snapped(Rect(x: 404, y: 405, width: 200, height: 100), all, [other])
        let edge = snapped(Rect(x: 10, y: 33, width: 200, height: 100), all, [])
        let apart = snapped(Rect(x: 95, y: 600, width: 300, height: 100), all, [other])
        #expect(
            aligned == Rect(x: 400, y: 408, width: 200, height: 100)
                && edge == Rect(x: 6, y: 28, width: 200, height: 100)
                && apart.x == 95,
            Comment(
                rawValue: "a window lines up with the side alike of one it stands apart from, lands on the tile area's "
                    + "edges, and meets no window it is not beside"
            )
        )
        let grown = snapped(Rect(x: 100, y: 150, width: 296, height: 200), [.right], [other])
        let held = snapped(Rect(x: 100, y: 150, width: 296, height: 200), [.left], [other])
        let least = Layout.snapped(
            Rect(x: 395, y: 150, width: 125, height: 200),
            sides: [.left],
            others: [other],
            area: area,
            minimum: Size(width: 130, height: 48)
        )
        #expect(
            grown == Rect(x: 100, y: 150, width: 292, height: 200)
                && held == Rect(x: 100, y: 150, width: 296, height: 200)
                && least.x == 395,
            Comment(
                rawValue: "a resize moves only the sides it drags onto an edge they come near, the others where they "
                    + "are, never below the minimum"
            )
        )
    }
}
