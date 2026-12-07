//
//  MarksTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
@testable import DeckitShell

// The marks, from cli/test/desktop.js's marksChecks and typingChecks on `MARKS`: each `#expect` one of its checks on
// the same inputs, named as it.
@Suite("Marks")
struct MarksTests {
    // MARK: - Property
    private enum ID: Hashable {
        case window(Int)
        case band
    }

    private static func rect(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Rect {
        Rect(x: x, y: y, width: width, height: height)
    }

    private static func cover(_ frame: Rect, _ radius: Double) -> Marks.Cover {
        Marks.Cover(x: frame.x, y: frame.y, width: frame.width, height: frame.height, radius: radius)
    }

    private static func holds(_ cover: Marks.Cover, _ at: Point) -> Bool {
        at.x >= cover.x && at.y >= cover.y && at.x < cover.x + cover.width && at.y < cover.y + cover.height
    }

    private let back = Marks.Stand(id: ID.window(1), frame: Self.rect(0, 0, 100, 100))
    private let front = Marks.Stand(id: ID.window(2), frame: Self.rect(50, 0, 100, 100))
    // Two windows, the band of the host's bar and a view over it, as a screen's stack holds them.
    private let lower = Marks.Stand(id: ID.window(1), frame: Self.rect(0, 0, 100, 100), radius: 16)
    private let upper = Marks.Stand(id: ID.window(2), frame: Self.rect(50, 0, 100, 100), radius: 16)
    private let band = Marks.Stand(id: ID.band, frame: Self.rect(0, 0, 400, 28), radius: 0)
    private let view = Marks.Stand(id: ID.window(9), frame: Self.rect(300, 4, 80, 120), radius: 12)
    private let whole = Point(x: 60, y: 40)
    private let half = Point(x: 45, y: 40)

    // MARK: - Test
    @Test("the marks that tell seats apart are drawn while more than one seat sits")
    func apart() {
        // Then
        #expect(
            !Marks.apart(0) && !Marks.apart(1) && Marks.apart(2) && Marks.apart(3),
            "the marks that tell seats apart are drawn while more than one seat sits"
        )
    }

    @Test("what is in front at a point of a stack is the last of it the point is in, and nothing where none is")
    func topAt() {
        // Then
        #expect(
            Marks.topAt([back, front], Point(x: 60, y: 10)) == .window(2)
                && Marks.topAt([front, back], Point(x: 60, y: 10)) == .window(1)
                && Marks.topAt([back, front], Point(x: 10, y: 10)) == .window(1)
                && Marks.topAt([back, front], Point(x: 150, y: 10)) == nil
                && Marks.topAt([Marks.Stand<ID>](), Point(x: 0, y: 0)) == nil,
            "what is in front at a point of a stack is the last of it the point is in, and nothing where none is"
        )
    }

    // a cursor over a window of its seat's order is under the windows over that one on the viewer's screen: where one
    // of them holds its point it is covered whole, and beside that one its edge cuts it
    @Test("a cursor over a window of its seat's order is under the windows over that one on the viewer's screen")
    func underWindows() {
        // Given
        let cover = Self.cover(upper.frame, 16)

        // When
        let wholly = Marks.underOf(whole, [upper, lower], [lower, upper])
        let halfway = Marks.underOf(half, [upper, lower], [lower, upper])

        // Then
        #expect(
            wholly == [cover] && Self.holds(cover, whole) && halfway == [cover] && !Self.holds(cover, half)
                && cover.x - half.x == 5,
            Comment(
                rawValue: "a cursor over a window of its seat's order is under the windows over that one on the "
                    + "viewer's screen: where one of them holds its point it is covered whole, and beside that one "
                    + "its edge cuts it"
            )
        )
    }

    // a cursor over what is in front on the viewer's screen too is under nothing, and one whose pointer is nowhere yet
    // is under nothing
    @Test("a cursor over what is in front on the viewer's screen too is under nothing")
    func underNothing() {
        // When
        let clear = Marks.underOf(whole, [lower, upper], [lower, upper])
        let nowhere = Marks.underOf(nil, [lower], [upper])

        // Then
        #expect(
            clear == [] && nowhere == [],
            Comment(
                rawValue: "a cursor over what is in front on the viewer's screen too is under nothing, and one whose "
                    + "pointer is nowhere yet is under nothing"
            )
        )
    }

    // a cursor over what is not on the viewer's screen, a view shown for its seat alone or a window the viewer put
    // away, is not seen at all
    @Test("a cursor over what is not on the viewer's screen is not seen at all")
    func unseen() {
        // When
        let own = Marks.underOf(Point(x: 310, y: 60), [lower, band, view], [lower, band])
        let away = Marks.underOf(whole, [upper, lower], [upper])

        // Then
        #expect(
            own == nil && away == nil,
            Comment(
                rawValue: "a cursor over what is not on the viewer's screen, a view shown for its seat alone or a "
                    + "window the viewer put away, is not seen at all"
            )
        )
    }

    @Test("a cursor over the band of the host's bar is under a view the viewer has over it, and over no window")
    func underBand() {
        // When
        let answer = Marks.underOf(Point(x: 310, y: 10), [lower, band], [lower, band, view])

        // Then
        #expect(
            answer == [Self.cover(view.frame, 12)],
            "a cursor over the band of the host's bar is under a view the viewer has over it, and over no window"
        )
    }

    // a cursor over the bare desktop is under all that stands on the viewer's screen, each with the radius of its
    // corners, none for what names none
    @Test("a cursor over the bare desktop is under all that stands on the viewer's screen")
    func underAll() {
        // When
        let bare = Marks.underOf(Point(x: 200, y: 300), [lower, band], [lower, upper, band, view])
        let plain = Marks.underOf(whole, [upper, lower], [lower, Marks.Stand(id: ID.window(2), frame: upper.frame)])

        // Then
        #expect(
            bare == [
                Self.cover(lower.frame, 16), Self.cover(upper.frame, 16), Self.cover(band.frame, 0),
                Self.cover(view.frame, 12)
            ] && plain?.first?.radius == 0,
            Comment(
                rawValue: "a cursor over the bare desktop is under all that stands on the viewer's screen, each with "
                    + "the radius of its corners, none for what names none"
            )
        )
    }

    @Test("a cursor is drawn at its point of the desktop, under what covers it there, and one nowhere yet at none")
    func cursorOn() {
        // When
        let inside = Marks.cursorOn(Point(x: 60, y: 140), [lower, upper], [lower, upper])
        let nowhere = Marks.cursorOn(nil, [lower], [lower])

        // Then
        #expect(
            inside == Marks.Cursor(
                at: Point(x: 60, y: 140),
                under: [
                    Marks.Cover(x: 0, y: 0, width: 100, height: 100, radius: 16),
                    Marks.Cover(x: 50, y: 0, width: 100, height: 100, radius: 16)
                ]
            ) && nowhere == Marks.Cursor(at: nil, under: []),
            "a cursor is drawn at its point of the desktop, under what covers it there, and one nowhere yet at none"
        )
    }

    @Test("a cursor glides only by how its place was named: at a ref, and at once at a point")
    func glides() {
        // Then
        #expect(
            Marks.glides(.ref) && !Marks.glides(.point) && !Marks.glides(nil),
            "a cursor glides only by how its place was named: at a ref, and at once at a point"
        )
    }

    @Test("a cursor's name shows for a set time from its pointer's last act, and not for a pointer that did nothing")
    func nameLeft() {
        // Given
        let name = Marks.name

        // When
        let left = [
            Marks.nameLeft(nil, 5000),
            Marks.nameLeft(100, 100),
            Marks.nameLeft(100, 99 + name),
            Marks.nameLeft(100, 100 + name),
            Marks.nameLeft(100, 9000)
        ]

        // Then
        #expect(
            name > 0 && left == [0, name, 1, 0, 0],
            "a cursor's name shows for a set time from its pointer's last act, and not for a pointer that did nothing"
        )
    }

    @Test("the ring of a window that is the key window of several seats is shared between them, side by side")
    func sharesOf() {
        // When
        let shares = [Marks.sharesOf(1, 0), Marks.sharesOf(2, 0), Marks.sharesOf(2, 1), Marks.sharesOf(4, 1)]

        // Then
        #expect(
            shares.map { [$0.before, $0.after] } == [[0, 0], [0, 50], [50, 0], [25, 50]],
            "the ring of a window that is the key window of several seats is shared between them, side by side"
        )
    }

    // the ring round a field leaves a little room off it on every side, is a thin line, and its corners go round the
    // field's where their radius is known, and are a little round where not
    @Test("the ring round a field leaves a little room off it on every side, is a thin line")
    func ringOf() {
        // Given
        let (room, line, radius) = (Marks.ring.room, Marks.ring.line, Marks.ring.radius)

        // When
        let round = [
            Marks.ringOf(Self.rect(10, 20, 100, 30)),
            Marks.ringOf(Self.rect(0, 0, 8, 8), radius: 6)
        ]

        // Then
        #expect(
            room == 2 && line < 2
                && round[0] == Marks.Ring(
                    x: 10 - room - line,
                    y: 20 - room - line,
                    width: 100 + 2 * (room + line),
                    height: 30 + 2 * (room + line),
                    radius: 4,
                    line: line
                )
                && round[1].radius == 6 + room + line && radius == 4,
            Comment(
                rawValue: "the ring round a field leaves a little room off it on every side, is a thin line, and its "
                    + "corners go round the field's where their radius is known, and are a little round where not"
            )
        )
    }
}
