//
//  Layout.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// Where windows go on the desktop and the parts of their frames.
public enum Layout {
    // MARK: - Property
    // A window's frame: the margin its shadow takes around it, as far as the key window's shadow reaches below it, the
    // rounding of its corners, and its title bar's height where its mod gives none, the kit's title bar's, a 32 control
    // with 8 above and below.
    public static let shadow: Double = 48
    public static let radius: Double = 16
    public static let titleBarHeight: Double = 48
    // The buttons in the title bar, their size and the room between them; the group's width; how far in from the
    // frame's left they stand where the mod gives no origin, as far as they stand down in the default bar; and the room
    // a window keeps past the title bar area's start.
    public static let buttonSize: Double = 12
    public static let buttonGap: Double = 8
    static let group = Double(Button.allCases.count) * buttonSize + Double(Button.allCases.count - 1) * buttonGap
    static let inset = (titleBarHeight - buttonSize) / 2
    static let room: Double = 42
    // The title bar of a window opened with no options of its own.
    public static let defaultBar = Bar()
    // A window is never smaller than its buttons with room past them and its title bar.
    public static let minimum = Size(width: defaultBar.areaX + room, height: titleBarHeight)
    // How far a new window stands from the key window.
    static let cascade: Double = 24
    // How much of a window's title bar stays on the desktop, so it can always be dragged back.
    static let keptAcross: Double = 64
    // Where panel windows stand in the host's bar: in from its right end, a floating surface's margin, and apart.
    public static let panelMargin: Double = 8
    public static let panelGap: Double = 8
    // Where a window dragged by its title bar is let go to take a tile: the pointer this near a side of the tile area
    // or past it, a hand's slack, and a corner as far along a side as a title bar may be kept across.
    public static let dropEdge: Double = 8
    public static let dropCorner: Double = keptAcross
    // How near an edge of a window the hand moves or resizes comes to a line it can meet before it lands there: as far
    // as a hand aiming at a line falls short or long of it, so it never holds a side the hand pulls on past that.
    public static let snap: Double = 8
    // How far out from a side of a window a press holds that side, a side's reach, and how wide the square about a
    // corner's point is that holds the corner.
    public static let reach: Double = 8
    public static let corner: Double = 24
    // The handle a window shows where a pointer is in a reach, drawn in the window over its content: a stroke `length`
    // long and `thickness` thick along the window's outline, `gap` in from it, round at both ends.
    public static let handleLength: Double = 40
    public static let handleThickness: Double = 4
    public static let handleGap: Double = 4
    // How far in from a window's outline its handles' middle line runs, and how round that line is at a corner.
    static let handleIn = handleGap + handleThickness / 2
    static let handleRadius = radius - handleIn

    // MARK: - Public
    // Where normal windows show in a rect, the desktop, or a stage of a size at 0,0, with `strip` px at its top for the
    // host's bar: the rect under the bar.
    public static func desktopOf(_ rect: Rect, strip: Double) -> Rect {
        Rect(x: rect.x, y: rect.y + strip, width: rect.width, height: max(0, rect.height - strip))
    }

    // Where a zoomed window goes and what its tiles split: the desktop but a side's reach along each of its sides, so
    // every edge of a window there can be held.
    public static func tiledIn(_ desktop: Rect) -> Rect {
        Rect(
            x: desktop.x + reach,
            y: desktop.y + reach,
            width: max(0, desktop.width - 2 * reach),
            height: max(0, desktop.height - 2 * reach)
        )
    }

    // The minimum a window has: the one its mod gives, no smaller than its buttons with room past them and its title
    // bar.
    public static func minimumOf(_ size: Size = Size(width: 0, height: 0), bar: Bar = defaultBar) -> Size {
        Size(width: max(bar.areaX + room, size.width), height: max(bar.height, size.height))
    }

    // Where a new window `size` big opens: its `restored` frame, or cascaded from the top left of `after`, the frame of
    // the window it follows, or centred on the desktop; kept where its title bar can be reached.
    public static func placed(
        size: Size,
        restored: Rect? = nil,
        after: Rect? = nil,
        desktop: Rect,
        bar: Double = titleBarHeight
    ) -> Rect {
        if let restored { return kept(restored, desktop: desktop, bar: bar) }
        if let after {
            let x = after.x + cascade
            let y = after.y + cascade
            let fits = x + size.width <= desktop.x + desktop.width && y + size.height <= desktop.y + desktop.height
            let at = fits ? Point(x: x, y: y) : Point(x: desktop.x + cascade, y: desktop.y + cascade)
            return kept(Rect(x: at.x, y: at.y, size: size), desktop: desktop, bar: bar)
        }
        let x = desktop.x + max(0, (desktop.width - size.width) / 2)
        let y = desktop.y + max(0, (desktop.height - size.height) / 3)
        return kept(Rect(x: x, y: y, size: size), desktop: desktop, bar: bar)
    }

    // The frame moved so its title bar, `bar` high, stays on the desktop, at least `keptAcross` px of it across, its
    // top no higher than a side's reach under the desktop's top, where the top edge can be held.
    public static func kept(_ frame: Rect, desktop: Rect, bar: Double = titleBarHeight) -> Rect {
        let left = desktop.x + keptAcross - frame.width
        let right = desktop.x + desktop.width - keptAcross
        let bottom = desktop.y + desktop.height - bar
        return Rect(
            x: min(right, max(left, frame.x)),
            y: min(bottom, max(desktop.y + reach, frame.y)),
            width: frame.width,
            height: frame.height
        ).rounded()
    }

    // The frame a mod's resize sets of a window at `frame`: `size`, its top left where it was, then brought into reach
    // of `desktop`, the desktop under the bar, as kept brings it; its size as it is.
    public static func sizedIn(_ frame: Rect, size: Size, desktop: Rect, bar: Double = titleBarHeight) -> Rect {
        let at = kept(Rect(x: frame.x, y: frame.y, size: size), desktop: desktop, bar: bar)
        return Rect(x: at.x, y: at.y, size: size)
    }

    // The frames of the panel windows in the bar, each of its size, in the order they opened, in a stage `width` wide
    // with the host's bar `bar` high across its top. They stand in the bar right to left from `panelMargin` in from its
    // right end, `panelGap` apart, each no higher than the bar and centred on its height.
    public static func panelsIn(_ panels: [Size], width: Double, bar: Double) -> [Rect] {
        var right = width - panelMargin
        return panels.map { size in
            let across = size.width.halfUp
            let high = min(size.height.halfUp, bar)
            let frame = Rect(x: right - across, y: ((bar - high) / 2).halfUp, width: across, height: high)
            right = frame.x - panelGap
            return frame
        }
    }

    // The room each of `panels`, as panelsIn takes them, has in the bar, in their order: the bar's width past the
    // host's controls, `controls` wide from its left end, less `panelMargin` at each end and what each other panel
    // window in the bar takes, its width and `panelGap`, and the bar's height.
    public static func roomsIn(_ panels: [Size], width: Double, bar: Double, controls: Double) -> [Size] {
        let taken = panels.reduce(0) { sum, size in sum + size.width.halfUp + panelGap }
        let whole = width - controls - 2 * panelMargin
        return panels.map { size in
            let others = taken - size.width.halfUp - panelGap
            return Size(width: max(0, whole - others), height: bar)
        }
    }

    // The rounding of the frame of a panel window in the bar: a capsule.
    public static func panelRadius(_ frame: Rect) -> Double {
        frame.height / 2
    }

    // The frame as a drag leaves it while it goes, its top no higher than a side's reach under the host's bar, where
    // the top edge can be held: one moved stays there, and one whose top edge is dragged stops there.
    public static func underBar(_ frame: Rect, desktop: Rect, moved: Bool) -> Rect {
        let top = desktop.y + reach
        if frame.y >= top { return frame }
        if moved { return Rect(x: frame.x, y: top, width: frame.width, height: frame.height) }
        return Rect(x: frame.x, y: top, width: frame.width, height: max(0, frame.height - (top - frame.y)))
    }

    // The frame `from` resized by a drag of its `edge` by `dx`, `dy`. The opposite side stays put at the minimum.
    public static func resized(_ from: Rect, edge: Edge, dx: Double, dy: Double, minimum: Size) -> Rect {
        let sides = edge.sides
        var frame = from
        if sides.contains(.right) { frame.width = max(minimum.width, from.width + dx) }
        if sides.contains(.bottom) { frame.height = max(minimum.height, from.height + dy) }
        if sides.contains(.left) {
            frame.width = max(minimum.width, from.width - dx)
            frame.x = from.x + from.width - frame.width
        }
        if sides.contains(.top) {
            frame.height = max(minimum.height, from.height - dy)
            frame.y = from.y + from.height - frame.height
        }
        return frame.rounded()
    }

    // The parts of a window's frame at `frame`: `rect`, the frame's own surface, grown by its shadow; `window`, the
    // window in that surface; and `edges`, the reaches that resize it, each in the surface, the corners' first, as they
    // win where they meet a side's, a corner's square partly in the window, where the content, laid over the frame,
    // takes a press first.
    public static func partsOf(_ frame: Rect) -> Parts {
        let rect = Rect(
            x: frame.x - shadow,
            y: frame.y - shadow,
            width: frame.width + 2 * shadow,
            height: frame.height + 2 * shadow
        )
        let window = Rect(x: shadow, y: shadow, width: frame.width, height: frame.height)
        let outer = shadow - reach
        let band = { (edge: Edge, x: Double, y: Double, width: Double, height: Double) in
            Reach(edge: edge, rect: Rect(x: x, y: y, width: width, height: height))
        }
        let square = { (edge: Edge, x: Double, y: Double) in
            band(edge, x - corner / 2, y - corner / 2, corner, corner)
        }
        let far = Point(x: shadow + frame.width, y: shadow + frame.height)
        let edges = [
            square(.topLeft, shadow, shadow),
            square(.topRight, far.x, shadow),
            square(.bottomLeft, shadow, far.y),
            square(.bottomRight, far.x, far.y),
            band(.top, shadow, outer, frame.width, reach),
            band(.bottom, shadow, far.y, frame.width, reach),
            band(.left, outer, shadow, reach, frame.height),
            band(.right, far.x, shadow, reach, frame.height)
        ]
        return Parts(rect: rect, window: window, edges: edges)
    }

    // Each button's room in the buttons' surface, in their order.
    public static func buttonsOf(_ bar: Bar = defaultBar) -> [(button: Button, rect: Rect)] {
        Button.allCases.enumerated().map { at, button in
            let x = bar.x + Double(at) * (buttonSize + buttonGap)
            return (button, Rect(x: x, y: bar.y, width: buttonSize, height: buttonSize))
        }
    }

    // What the content of a window with the title bar `bar` is told of it, where the buttons stand over its top and the
    // title bar area starts; or nil, for content under no bar of the shell's.
    public static func guideOf(_ bar: Bar?) -> Guide? {
        guard let bar, bar.style != .titled else { return nil }
        return Guide(height: bar.height, controlsWidth: bar.areaX)
    }

    // A titled window has the shell's title bar over its content: the frame `size` big holds the content and that bar,
    // and the content is laid in the frame below it.
    public static func framedSize(_ size: Size, bar: Bar = defaultBar) -> Size {
        bar.style == .titled ? Size(width: size.width, height: size.height + bar.height) : size
    }

    public static func contentOf(_ frame: Rect, bar: Bar = defaultBar) -> Rect {
        guard bar.style == .titled else { return frame }
        return Rect(x: frame.x, y: frame.y + bar.height, width: frame.width, height: max(0, frame.height - bar.height))
    }

    // The title bar the shell draws for a titled window, in the frame's surface (partsOf `rect`).
    public static func titleBarOf(_ frame: Rect, bar: Bar = defaultBar) -> Rect {
        Rect(x: shadow, y: shadow, width: frame.width, height: bar.height)
    }

    // The frame of the tile `tile` in the tile area `area`: the tiles stand `reach` apart, the left half takes half the
    // width the gap leaves rounded, the right half what is left, the top quarters half the height the gap leaves
    // rounded and the bottom ones what is left.
    public static func tileOf(_ tile: Tile, area: Rect) -> Rect {
        if tile == .fill { return area.rounded() }
        let sides = tile.sides
        let half = Size(width: ((area.width - reach) / 2).halfUp, height: ((area.height - reach) / 2).halfUp)
        let left = sides.contains(.left)
        let quarter = sides.contains(.top) || sides.contains(.bottom)
        let top = !sides.contains(.bottom)
        return Rect(
            x: left ? area.x : area.x + half.width + reach,
            y: quarter && !top ? area.y + half.height + reach : area.y,
            width: left ? half.width : area.width - half.width - reach,
            height: quarter ? (top ? half.height : area.height - half.height - reach) : area.height
        ).rounded()
    }

    // The tile a window dragged by its title bar takes let go with the pointer at `point` on the stage, or nil: a half
    // at the tile area's left or right side, a quarter at its corner along that side, and the whole of it at its top.
    public static func dropAt(_ point: Point, area: Rect) -> Tile? {
        let left = point.x <= area.x + dropEdge
        let right = point.x >= area.x + area.width - dropEdge
        if left || right {
            if point.y <= area.y + dropCorner { return left ? .topLeft : .topRight }
            if point.y >= area.y + area.height - dropCorner { return left ? .bottomLeft : .bottomRight }
            return left ? .left : .right
        }
        return point.y <= area.y + dropEdge ? .fill : nil
    }

    // The frame a hand moves or resizes with each of its `sides` that comes within `snap` of a line it can meet landing
    // on the nearest: a side of the tile area `area`, or by a window in `others` beside it, one no further off than
    // that, the line `reach` out from the side facing it, as tiles stand apart, and the line of the side alike. A move
    // names all four sides and moves the frame whole; a resize moves the sides it names, never below `minimum`. Between
    // the lines it follows as it is.
    public static func snapped(
        _ frame: Rect,
        sides: Set<Side>,
        others: [Rect],
        area: Rect,
        minimum: Size = Layout.minimum
    ) -> Rect {
        let off = reach + snap
        let beside = { (from: Double, length: Double, at: Double, size: Double) in
            from < at + size + off && at < from + length + off
        }
        let across = others.filter { other in beside(frame.y, frame.height, other.y, other.height) }
        let along = others.filter { other in beside(frame.x, frame.width, other.x, other.width) }
        let ends = [area.x, area.x + area.width]
        let starts = [area.y, area.y + area.height]
        let lefts = ends + across.flatMap { other in [other.x, other.x + other.width + reach] }
        let rights = ends + across.flatMap { other in [other.x + other.width, other.x - reach] }
        let tops = starts + along.flatMap { other in [other.y, other.y + other.height + reach] }
        let bottoms = starts + along.flatMap { other in [other.y + other.height, other.y - reach] }
        let pull = { (at: Double, lines: [Double]) -> Double? in
            let line = lines.reduce(Double.infinity) { best, line in abs(line - at) <= abs(best - at) ? line : best }
            return abs(line - at) <= snap ? line - at : nil
        }
        var (x, y, width, height) = (frame.x, frame.y, frame.width, frame.height)
        if sides.count == 4 {
            let least = { (ds: [Double]) in
                ds.reduce(ds.first ?? 0) { best, d in abs(d) < abs(best) ? d : best }
            }
            let dx = [pull(x, lefts), pull(x + width, rights)].compactMap { $0 }
            let dy = [pull(y, tops), pull(y + height, bottoms)].compactMap { $0 }
            return Rect(x: x + least(dx), y: y + least(dy), width: width, height: height).rounded()
        }
        let right = x + width
        let bottom = y + height
        if sides.contains(.left), let d = pull(x, lefts), right - (x + d) >= minimum.width {
            x += d
            width = right - x
        }
        if sides.contains(.right), let d = pull(right, rights), right + d - x >= minimum.width {
            width = right + d - x
        }
        if sides.contains(.top), let d = pull(y, tops), bottom - (y + d) >= minimum.height {
            y += d
            height = bottom - y
        }
        if sides.contains(.bottom), let d = pull(bottom, bottoms), bottom + d - y >= minimum.height {
            height = bottom + d - y
        }
        return Rect(x: x, y: y, width: width, height: height).rounded()
    }

    // The line a window's handles are drawn along, for a window `size` big, from its top left: `path`, closed,
    // clockwise from the left end of its top side, and `length`, how long it is.
    public static func outlineOf(_ size: Size) -> (path: String, length: Double) {
        let (r, at) = (handleRadius, handleIn)
        let (across, down) = sidesOf(size)
        let arc = { (x: Double, y: Double) in "a\(written(r)) \(written(r)) 0 0 1 \(written(x)) \(written(y))" }
        let path =
            "M\(written(at + r)) \(written(at))h\(written(across))\(arc(r, r))v\(written(down))\(arc(-r, r))"
            + "h\(written(-across))\(arc(-r, -r))v\(written(-down))\(arc(r, -r))z"
        return (path, 2 * (across + down) + 2 * Double.pi * r)
    }

    // How far along a window's outline (outlineOf) the middle of a handle is, for a pointer at `point`, from the
    // window's top left, in the reach of `edge`: abreast of the pointer on a side, and at the middle of a corner's
    // rounding.
    public static func alongOf(_ size: Size, edge: Edge, point: Point) -> Double {
        let (across, down) = sidesOf(size)
        let quarter = Double.pi * handleRadius / 2
        let on = { (from: Double, side: Double) in min(side, max(0, from - radius)) }
        let starts = [0, across + quarter, across + down + 2 * quarter, 2 * across + down + 3 * quarter]
        let straights = [across, down]
        if let corner = [Edge.topRight, .bottomRight, .bottomLeft, .topLeft].firstIndex(of: edge) {
            return starts[corner] + straights[corner % 2] + quarter / 2
        }
        let side = [Edge.top, .right, .bottom, .left].firstIndex(of: edge) ?? 0
        let from = [point.x, point.y, size.width - point.x, size.height - point.y][side]
        return starts[side] + on(from, straights[side % 2])
    }

    // MARK: - Private
    // How long the straight parts of a window's outline are, across and down.
    private static func sidesOf(_ size: Size) -> (Double, Double) {
        (max(0, size.width - 2 * radius), max(0, size.height - 2 * radius))
    }

    // A number as a path writes it: a whole one with no fraction.
    private static func written(_ value: Double) -> String {
        value == value.rounded() && abs(value) < 1e15 ? String(Int(value)) : String(value)
    }
}

extension Layout {
    public enum Side: String, Sendable {
        case top
        case bottom
        case left
        case right
    }

    // The sides and the corners a drag of which resizes a window, as partsOf names them.
    public enum Edge: String, CaseIterable, Sendable {
        case top
        case bottom
        case left
        case right
        case topLeft = "top-left"
        case topRight = "top-right"
        case bottomLeft = "bottom-left"
        case bottomRight = "bottom-right"

        // The sides it moves.
        public var sides: Set<Side> { Set(rawValue.split(separator: "-").compactMap { Side(rawValue: String($0)) }) }
    }

    // The tiles a window takes in the tile area: its halves, its quarters and the whole of it, which stand `reach`
    // apart.
    public enum Tile: String, CaseIterable, Sendable {
        case left
        case right
        case topLeft = "top-left"
        case topRight = "top-right"
        case bottomLeft = "bottom-left"
        case bottomRight = "bottom-right"
        case fill

        var sides: Set<Side> { Set(rawValue.split(separator: "-").compactMap { Side(rawValue: String($0)) }) }
    }

    // The buttons in the title bar.
    public enum Button: String, CaseIterable, Sendable {
        case close
        case minimize
        case zoom
    }

    // A window's title bar from what it opened with: `style` titled, the bar the shell draws with the window's title
    // over the content, or unified, the content under a transparent bar that is its toolbar; `height`; `origin` where
    // the buttons' group stands from the frame's top left, each left out for the default, `inset` in and centred on the
    // height, a `y` past the bar's bottom standing it there; and `enabled`, whether each button acts. `areaX` is where
    // the title bar area starts, one gap past the group.
    public struct Bar: Hashable, Sendable {
        public enum Style: String, Sendable {
            case titled
            case unified
        }

        // MARK: - Property
        public let style: Style
        public let height: Double
        public let x: Double
        public let y: Double
        public let enabled: [Button: Bool]

        public var areaX: Double { x + group + buttonGap }

        // MARK: - Initializer
        public init(
            style: Style = .titled,
            height: Double = titleBarHeight,
            origin: (x: Double?, y: Double?) = (nil, nil),
            enabled: [Button: Bool] = [:]
        ) {
            let lowest = height - buttonSize
            self.style = style
            self.height = height
            x = max(0, origin.x ?? inset).halfUp
            y = min(lowest, max(0, origin.y ?? lowest / 2)).halfUp
            self.enabled = Dictionary(uniqueKeysWithValues: Button.allCases.map { ($0, enabled[$0] != false) })
        }
    }

    // A reach that resizes a window: the edge it holds and its rect in the frame's surface.
    public struct Reach: Hashable, Sendable {
        public let edge: Edge
        public let rect: Rect
    }

    public struct Parts: Hashable, Sendable {
        public let rect: Rect
        public let window: Rect
        public let edges: [Reach]
    }

    // What the content of a window is told of the title bar over it.
    public struct Guide: Hashable, Sendable {
        public let height: Double
        public let controlsWidth: Double
    }
}
