//
//  Marks.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// What marks a seat on the screen of the seat that views it, as plain data.
public enum Marks {
    // What stands on a screen: its `id`, its `frame` on the stage and the `radius` of its corners.
    public struct Stand<ID: Hashable>: Hashable {
        // MARK: - Property
        public var id: ID
        public var frame: Rect
        public var radius: Double

        // MARK: - Initializer
        public init(id: ID, frame: Rect, radius: Double = 0) {
            self.id = id
            self.frame = frame
            self.radius = radius
        }
    }

    // What covers a cursor: a rect on the stage and the radius of its corners.
    public struct Cover: Hashable, Sendable {
        // MARK: - Property
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
        public var radius: Double

        // MARK: - Initializer
        public init(x: Double, y: Double, width: Double, height: Double, radius: Double) {
            self.x = x
            self.y = y
            self.width = width
            self.height = height
            self.radius = radius
        }
    }

    // Where a seat's cursor is drawn, nil for one nowhere yet, and what covers it on the viewer's screen, nil where
    // nothing of it is seen.
    public struct Cursor: Hashable, Sendable {
        public var at: Point?
        public var under: [Cover]?
    }

    // The measures of the ring round what a seat types in: its `room` off the field, its `line`'s width, and its
    // corners' `radius` round a field the radius of whose corners is not known.
    public struct Measure: Hashable, Sendable {
        public let room: Double
        public let line: Double
        public let radius: Double
    }

    // A ring drawn round a field: its rect, the radius of its corners and its line's width.
    public struct Ring: Hashable, Sendable {
        // MARK: - Property
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
        public var radius: Double
        public var line: Double

        // MARK: - Initializer
        public init(x: Double, y: Double, width: Double, height: Double, radius: Double, line: Double) {
            self.x = x
            self.y = y
            self.width = width
            self.height = height
            self.radius = radius
            self.line = line
        }
    }

    // The share of a ring's length a seat has: how much of the length lies `before` its share and `after` it, in
    // hundredths.
    public struct Share: Hashable, Sendable {
        public var before: Double
        public var after: Double
    }

    // MARK: - Property
    // How long the name beside a seat's cursor shows after its pointer's last act, ms.
    public static let name: Double = 1500
    public static let ring = Measure(room: 2, line: 1, radius: 4)
    // How far a seat's cursor is drawn across and down from its point.
    public static let mark: Double = 16

    // MARK: - Public
    // The id of what is in front at `point` in `stack`, from the back, or nil where none of it is.
    public static func topAt<ID>(_ stack: [Stand<ID>], _ point: Point) -> ID? {
        stack.last { contains($0.frame, point) }?.id
    }

    // What covers, on the viewer's screen, what a seat's pointer at `point` is over, from the back, each with the
    // radius of its corners. `own` is what stands on the seat's own screen and `viewed` what stands on the viewer's,
    // each from the back. The pointer is over what is in front at it on its own screen, or the bare desktop under all
    // of it, and a cursor is in the layer of what its pointer is over: all that lies over that on the viewer's screen
    // covers it. Nil where what the pointer is over is not on the viewer's screen, so nothing of the cursor is seen;
    // nothing for a pointer that is nowhere yet.
    public static func underOf<ID>(_ point: Point?, _ own: [Stand<ID>], _ viewed: [Stand<ID>]) -> [Cover]? {
        guard let point else { return [] }
        let over = topAt(own, point)
        let at: Int
        if let over {
            guard let index = viewed.firstIndex(where: { $0.id == over }) else { return nil }
            at = index
        } else {
            at = -1
        }
        return viewed[(at + 1)...].map {
            Cover(x: $0.frame.x, y: $0.frame.y, width: $0.frame.width, height: $0.frame.height, radius: $0.radius)
        }
    }

    // Where the cursor of a seat whose pointer is at `point` of the desktop is drawn, and what covers it on the
    // viewer's screen, as underOf answers it of `own` and `viewed`; one nowhere yet is at nil, under nothing.
    public static func cursorOn<ID>(_ point: Point?, _ own: [Stand<ID>], _ viewed: [Stand<ID>]) -> Cursor {
        guard let point else { return Cursor(at: nil, under: []) }
        return Cursor(at: point, under: underOf(point, own, viewed))
    }

    // How long the name beside a seat's cursor still shows, ms: for `name` from its pointer's last act, a move, a
    // press, a let go or a scroll, at `acted` on the clock that reads `now`, or 0 for a pointer that did nothing yet.
    // At 0 the name is folded and the arrow is drawn alone.
    public static func nameLeft(_ acted: Double?, _ now: Double) -> Double {
        guard let acted else { return 0 }
        return max(0, name - (now - acted))
    }

    // The ring drawn round the field at `rect`: a line `ring.line` wide that leaves `ring.room` between it and the
    // field on every side, its corners round the field's, whose radius is `radius`, or of `ring.radius` where that is
    // not known, nil.
    public static func ringOf(_ rect: Rect, radius: Double? = nil) -> Ring {
        let out = ring.room + ring.line
        return Ring(
            x: rect.x - out,
            y: rect.y - out,
            width: rect.width + 2 * out,
            height: rect.height + 2 * out,
            radius: radius.map { $0 + out } ?? ring.radius,
            line: ring.line
        )
    }

    // Whether a seat's cursor glides to where a pointer event puts it, by how the event named its place
    // (Routes.placeOf): only for a ref, where the pointer jumps to what a reading named. A pointer that moves is drawn
    // where it is at once, each event as it comes.
    public static func glides(_ place: Routes.Place?) -> Bool {
        place == .ref
    }

    // The share of a ring's length the seat `at` of the `count` that share it has, the seats side by side in their
    // order.
    public static func sharesOf(_ count: Int, _ at: Int) -> Share {
        let count = Double(count)
        let at = Double(at)
        return Share(before: 100 * at / count, after: 100 * (count - at - 1) / count)
    }

    // Whether the marks that tell seats apart, each seat's cursor and the ring round its key window, are drawn: while
    // more than one of `count` seats sits.
    public static func apart(_ count: Int) -> Bool {
        count > 1
    }

    // MARK: - Private
    private static func contains(_ frame: Rect, _ point: Point) -> Bool {
        point.x >= frame.x && point.y >= frame.y && point.x < frame.x + frame.width && point.y < frame.y + frame.height
    }
}
