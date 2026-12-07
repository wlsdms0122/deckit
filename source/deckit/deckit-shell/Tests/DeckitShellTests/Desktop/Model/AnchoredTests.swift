//
//  AnchoredTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
@testable import DeckitShell

// What stands by anchors and at places, from cli/test/desktop.js's anchoredChecks on ANCHORED: each `#expect` one of
// its checks on the same inputs, named as it.
@Suite("Anchored")
struct AnchoredTests {
    private typealias Window = Anchored.Window<Int>

    // MARK: - Property
    // A stage 800 by 500 with the host's bar 28 high: the band of `bar` in it, a window of `app` under it.
    private let bounds = Anchored.Bounds(stage: Size(width: 800, height: 500), desktop: rect(0, 28, 800, 472))
    private let items = [
        Anchor(id: "clock", rect: rect(100, 2, 60, 16), mod: "clock"),
        Anchor(id: "bell", rect: rect(20, 2, 24, 16), mod: "bell")
    ]
    private let size = Size(width: 320, height: 200)

    private var inBar: Window { band(rect(600, 4, 192, 20), items) }
    private var ofClock: Window { view(3, "clock", Anchor.Name(mod: "bar", id: "clock")) }

    // MARK: - Test
    @Test("every anchor told is named by its mod and its id, and of one id a mod names in two windows the first stands")
    func told() {
        // Given
        let second = Window(id: 2, mod: "bar", anchors: [Anchor(id: "clock", rect: rect(0, 0, 9, 9), mod: "bell")])

        // When
        let all = Anchored.toldBy([inBar, second])

        // Then
        #expect(
            all.map { "\($0.window),\($0.owner),\($0.id),\($0.mod)" } == ["1,bar,clock,clock", "1,bar,bell,bell"]
                && all[0].rect == rect(100, 2, 60, 16)
        )
    }

    @Test("an anchor given to another mod is refused, and one given to the asker or told by no window is not")
    func foreign() {
        // Given
        let second = Window(id: 2, mod: "bar", anchors: [Anchor(id: "clock", rect: rect(0, 0, 9, 9), mod: "bell")])
        let all = Anchored.toldBy([inBar, second])

        // When, then
        #expect(
            Anchored.isForeign(all, Anchor.Name(mod: "bar", id: "clock"), asker: "bell")
                && !Anchored.isForeign(all, Anchor.Name(mod: "bar", id: "clock"), asker: "clock")
                && !Anchored.isForeign(all, Anchor.Name(mod: "bar", id: "gone"), asker: "bell")
                && !Anchored.isForeign(all, Anchor.Name(mod: "clock", id: "clock"), asker: "bell")
        )
    }

    // a view is as wide as asked between 240 and 480 and as high as asked from 80 to the desktop less 16, and never
    // wider than the stage less 16
    @Test("a view is as wide as asked between 240 and 480 and as high as asked from 80 to the desktop less 16")
    func sized() {
        // Given
        let tight = Anchored.Bounds(stage: Size(width: 200, height: 60), desktop: rect(0, 28, 200, 32))

        // When, then
        #expect(
            Anchored.sizeOf(bounds, Size(width: 100, height: 10)) == Size(width: 240, height: 80)
                && Anchored.sizeOf(bounds, Size(width: 900, height: 900)) == Size(width: 480, height: 456)
                && Anchored.sizeOf(bounds, Size(width: 320.4, height: 200.6)) == Size(width: 320, height: 201)
                && Anchored.sizeOf(tight, size) == Size(width: 184, height: 16)
                && Anchored.View.margin == 8 && Anchored.View.radius == 12
        )
    }

    // a view stands 8 under its anchor, their right edges in line, and one under an anchor in the bar 8 under the
    // desktop's top
    @Test("a view stands 8 under its anchor")
    func under() {
        #expect(
            Anchored.placeOf(bounds, rect(300, 100, 40, 20), size) == rect(20, 128, 320, 200)
                && Anchored.placeOf(bounds, rect(700, 6, 60, 16), size) == rect(440, 36, 320, 200)
        )
    }

    // a view is kept 8 inside the stage's sides and 8 above the desktop's bottom, over its anchor where no room is
    // under it
    @Test("a view is kept 8 inside the stage's sides and 8 above the desktop's bottom")
    func kept() {
        #expect(
            Anchored.placeOf(bounds, rect(780, 6, 40, 16), size) == rect(472, 36, 320, 200)
                && Anchored.placeOf(bounds, rect(0, 100, 20, 20), size) == rect(8, 128, 320, 200)
                && Anchored.placeOf(bounds, rect(400, 450, 50, 30), size) == rect(130, 292, 320, 200)
        )
    }

    @Test("an anchor stands on the stage at its rect from its window's content, and the view bound to it under it")
    func stands() {
        // When
        let stood = Anchored.standingOf(bounds, [inBar, ofClock])

        // Then
        #expect(
            stood.anchors.map(\.id) == ["clock", "bell"]
                && stood.anchors.map(\.rect) == [rect(700, 6, 60, 16), rect(620, 6, 24, 16)]
                && stood.frames == [3: rect(440, 36, 320, 200)]
        )
    }

    @Test("a view moves as its anchor does, and stands anew at the size it asks")
    func moves() {
        // Given
        var grown = ofClock
        grown.size = Size(width: 400, height: 300)

        // When
        let moved = Anchored.standingOf(bounds, [band(rect(500, 4, 192, 20), items), ofClock])
        let regrown = Anchored.standingOf(bounds, [inBar, grown])

        // Then
        #expect(moved.frames[3] == rect(340, 36, 320, 200) && regrown.frames[3] == rect(360, 36, 400, 300))
    }

    // a view stands nowhere once its anchor is told no more, or while the window that tells it is not on the stage
    @Test("a view stands nowhere once its anchor is told no more")
    func gone() {
        // When
        let gone = Anchored.standingOf(bounds, [band(rect(600, 4, 192, 20), [items[1]]), ofClock])
        let away = Anchored.standingOf(bounds, [band(nil, items), ofClock])

        // Then
        #expect(gone.frames.isEmpty && gone.anchors.count == 1 && away.frames.isEmpty && away.anchors.isEmpty)
    }

    @Test("a view bound to an anchor given to another mod stands nowhere")
    func foreignStands() {
        // When
        let foreign = Anchored.standingOf(bounds, [inBar, view(4, "clock", Anchor.Name(mod: "bar", id: "bell"))])

        // Then
        #expect(foreign.frames.isEmpty && foreign.anchors.count == 2)
    }

    // an anchor a view tells stands once the view does, whichever opened first, and views bound to one another stand
    // nowhere
    @Test("an anchor a view tells stands once the view does")
    func chained() {
        // Given
        // The view of `clock` names an anchor in its own content for `bell`, whose view opened first; and two views
        // each bound to an anchor the other tells.
        let nested = view(
            3,
            "clock",
            Anchor.Name(mod: "bar", id: "clock"),
            [Anchor(id: "more", rect: rect(10, 20, 100, 30), mod: "bell")]
        )

        // When
        let bell = view(2, "bell", Anchor.Name(mod: "clock", id: "more"))
        let chained = Anchored.standingOf(bounds, [inBar, bell, nested])
        let circled = Anchored.standingOf(bounds, [
            view(5, "a", Anchor.Name(mod: "b", id: "one"), [Anchor(id: "one", rect: rect(0, 0, 9, 9), mod: "b")]),
            view(6, "b", Anchor.Name(mod: "a", id: "one"), [Anchor(id: "one", rect: rect(0, 0, 9, 9), mod: "a")])
        ])

        // Then
        #expect(
            chained.frames[2] == rect(230, 94, 320, 200) && chained.anchors.last?.rect == rect(450, 56, 100, 30)
                && circled.frames.isEmpty && circled.anchors.isEmpty
        )
    }

    // a view at the place top-right stands 8 under the desktop's top and 8 inside the stage's right side, one at
    // top-left 8 inside its left, under the host's bar and with none
    @Test("a view at the place top-right stands 8 under the desktop's top and 8 inside the stage's right side")
    func places() {
        // Given
        let bare = Anchored.Bounds(stage: Size(width: 800, height: 500), desktop: rect(0, 0, 800, 500))

        // When, then
        #expect(
            Anchored.placedAt(bounds, .topRight, size) == rect(472, 36, 320, 200)
                && Anchored.placedAt(bounds, .topLeft, size) == rect(8, 36, 320, 200)
                && Anchored.placedAt(bare, .topRight, size) == rect(472, 8, 320, 200)
                && Anchored.placedAt(bare, .topLeft, size) == rect(8, 8, 320, 200)
        )
    }

    // a view at a place is held to the sizes of a view under an anchor, so it stays 8 inside the stage and above the
    // desktop's bottom
    @Test("a view at a place is held to the sizes of a view under an anchor")
    func placesHeld() {
        // Given
        let bare = Anchored.Bounds(stage: Size(width: 800, height: 500), desktop: rect(0, 0, 800, 500))
        let tight = Anchored.Bounds(stage: Size(width: 200, height: 60), desktop: rect(0, 28, 200, 32))

        // When
        let held = [
            Anchored.placedAt(bounds, .topRight, Size(width: 100, height: 10)),
            Anchored.placedAt(bounds, .topRight, Size(width: 900, height: 900)),
            Anchored.placedAt(bare, .topLeft, Size(width: 900, height: 900)),
            Anchored.placedAt(tight, .topRight, size),
            Anchored.placedAt(tight, .topLeft, size)
        ]

        // Then
        #expect(
            held == [
                rect(552, 36, 240, 80),
                rect(312, 36, 480, 456),
                rect(8, 8, 480, 484),
                rect(8, 36, 184, 16),
                rect(8, 36, 184, 16)
            ]
        )
    }

    // the places are top-right and top-left and no other name is one, and a panel window with an anchor or a place is a
    // view
    @Test("the places are top-right and top-left and no other name is one")
    func placeNames() {
        // Given
        let none: [String?] = [nil, "", "bottom-right", "right", "toString"]

        // When, then
        #expect(
            Anchored.Place.allCases.map(\.rawValue) == ["top-right", "top-left"]
                && Anchored.Place.allCases.allSatisfy { Anchored.isPlace($0.rawValue) }
                && none.allSatisfy { !Anchored.isPlace($0) }
                && Anchored.isView(anchor: nil, place: .topRight)
                && Anchored.isView(anchor: Anchor.Name(mod: "bar", id: "clock"), place: nil)
                && !Anchored.isView(anchor: nil, place: nil)
        )
    }

    @Test("a view at a place stands with no anchor told, and an anchor it tells stands in it with the view bound to it")
    func placed() {
        // Given
        // A view of `bell` at a place, which names an anchor in its own content for `clock`.
        let toast = Window(
            id: 7,
            mod: "bell",
            anchors: [Anchor(id: "more", rect: rect(10, 20, 100, 30), mod: "clock")],
            place: .topRight,
            size: size
        )

        // When
        let placed = Anchored.standingOf(bounds, [toast, view(8, "clock", Anchor.Name(mod: "bell", id: "more"))])

        // Then
        #expect(
            placed.frames[7] == rect(472, 36, 320, 200)
                && placed.anchors.map(\.window) == [7] && placed.anchors.map(\.rect) == [rect(482, 56, 100, 30)]
                && placed.frames[8] == rect(262, 94, 320, 200)
        )
    }

    // MARK: - Private
    private func band(_ content: Rect?, _ anchors: [Anchor]) -> Window {
        Window(id: 1, mod: "bar", anchors: anchors, content: content)
    }

    private func view(_ id: Int, _ mod: String, _ anchor: Anchor.Name, _ anchors: [Anchor] = []) -> Window {
        Window(id: id, mod: mod, anchors: anchors, anchor: anchor, size: size)
    }
}

private func rect(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Rect {
    Rect(x: x, y: y, width: width, height: height)
}
