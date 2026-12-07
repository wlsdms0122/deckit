//
//  WindowManager.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// The desktop's windows as every seat shares them, each with its frame, its minimum size and the space it is in, and
// each seat's own: the space it is in, its order, back to front, every window in it, its key window and the windows it
// minimized. A seat is one user's pointer and keyboard, named by a token the caller keeps; every operation is one
// seat's. A seat's key window is its own: a window is the key window of any number of seats at once, and nothing of
// one seat changes another's. A seat sees the windows of its space alone, and its key window is in its space: one
// made key in another space takes the seat there, and as the seat changes space or its key window leaves it, the
// front window of its space it has not minimized becomes key. Spaces are named by the ids the caller keeps. Frames are
// never below the window's minimum.
public struct WindowManager<Seat: Hashable, ID: Hashable, Space: Hashable> {
    private struct Window {
        var frame: Rect
        let minimum: Size
        // The frame zoom left, or nil.
        var zoomed: Rect?
        // The tile it is in and the frame it had before, or nil.
        var tiled: (tile: Layout.Tile, before: Rect)?
        var space: Space
    }

    private struct Held {
        var space: Space
        var order: [ID]
        var key: ID?
        var minimized: Set<ID>
    }

    // MARK: - Property
    // The windows, in the order they opened.
    private var ids: [ID] = []
    private var windows: [ID: Window] = [:]
    // The seats, in the order they sat.
    public private(set) var seatOrder: [Seat] = []
    private var seats: [Seat: Held] = [:]

    // MARK: - Initializer
    public init() {}

    // MARK: - Public
    // A seat sits down in `space`: its order holds every window open, in the order they opened.
    public mutating func addSeat(_ seat: Seat, space: Space) {
        guard seats[seat] == nil else { return }
        seatOrder.append(seat)
        seats[seat] = Held(space: space, order: ids, key: nil, minimized: [])
    }

    // A seat leaves: its key window is its no more.
    public mutating func removeSeat(_ seat: Seat) {
        guard seats.removeValue(forKey: seat) != nil else { return }
        seatOrder.removeAll { $0 == seat }
    }

    // A window opens in `space`, by a seat: right behind each seat's key window, or in front for a seat with none. A
    // seat it is brought forward for orders it front.
    public mutating func open(by _: Seat, _ id: ID, frame: Rect, minimum: Size, space: Space) {
        if windows[id] == nil { ids.append(id) }
        windows[id] = Window(frame: fitted(frame, minimum), minimum: minimum, zoomed: nil, tiled: nil, space: space)
        for seat in seatOrder {
            let order = behindKey(seats[seat]!, id)
            seats[seat]!.order = order
        }
    }

    // A window closes for every seat; a seat whose key window it was makes key the next in its order.
    public mutating func close(by _: Seat, _ id: ID) {
        guard windows.removeValue(forKey: id) != nil else { return }
        ids.removeAll { $0 == id }
        for seat in seatOrder {
            seats[seat]!.order.removeAll { $0 == id }
            seats[seat]!.minimized.remove(id)
            guard seats[seat]!.key == id else { continue }
            seats[seat]!.key = nil
            next(seat)
        }
    }

    // In front in `by`'s order, out of what it minimized, and its key window unless `activates` is false: answers
    // whether it is its key window after.
    @discardableResult
    public mutating func orderFront(by seat: Seat, _ id: ID, activates: Bool = true) -> Bool {
        guard seats[seat] != nil, windows[id] != nil else { return false }
        seats[seat]!.minimized.remove(id)
        seats[seat]!.order.removeAll { $0 == id }
        seats[seat]!.order.append(id)
        return activates ? makeKey(by: seat, id) : seats[seat]!.key == id
    }

    // Right behind `by`'s key window in its order, or in front where it has none, out of what it minimized, and not
    // key: one in front of the key window already stays there.
    public mutating func orderBehindKey(by seat: Seat, _ id: ID) {
        guard var held = seats[seat], windows[id] != nil else { return }
        held.minimized.remove(id)
        defer { seats[seat] = held }
        if let key = held.key, let keyAt = held.order.firstIndex(of: key), let at = held.order.firstIndex(of: id),
            at > keyAt
        {
            return
        }
        held.order = behindKey(held, id)
    }

    // `by`'s key window, whichever other seats' key window it is, `by` gone to its space: answers whether it is, which
    // it is not while `by` has it minimized.
    @discardableResult
    public mutating func makeKey(by seat: Seat, _ id: ID) -> Bool {
        guard let held = seats[seat], let window = windows[id], !held.minimized.contains(id) else { return false }
        seats[seat]!.space = window.space
        seats[seat]!.key = id
        return true
    }

    // `by` goes to `space`: the front window there it has not minimized becomes its key window.
    public mutating func go(by seat: Seat, to space: Space) {
        guard let held = seats[seat], held.space != space else { return }
        seats[seat]!.space = space
        seats[seat]!.key = nil
        next(seat)
    }

    // The window `id` goes to `space`, its frame kept: a seat elsewhere whose key window it was has the next key.
    public mutating func moveWindow(_ id: ID, to space: Space) {
        guard windows[id] != nil else { return }
        windows[id]!.space = space
        for seat in seatOrder where seats[seat]!.key == id && seats[seat]!.space != space {
            seats[seat]!.key = nil
            next(seat)
        }
    }

    // Each window and each seat in the space `from` goes to the space `to`, as `from` is removed.
    public mutating func moveSpace(from: Space, to: Space) {
        for id in ids where windows[id]!.space == from { windows[id]!.space = to }
        for seat in seatOrder where seats[seat]!.space == from { seats[seat]!.space = to }
    }

    // Out of `by`'s view; its key window the next in its order if it was this one.
    public mutating func minimize(by seat: Seat, _ id: ID) {
        guard seats[seat] != nil, windows[id] != nil else { return }
        seats[seat]!.minimized.insert(id)
        guard seats[seat]!.key == id else { return }
        seats[seat]!.key = nil
        next(seat)
    }

    // The frame every seat sees, no smaller than the window's minimum: a frame set ends a zoom and a tile.
    public mutating func setFrame(by _: Seat, _ id: ID, _ frame: Rect) {
        guard var window = windows[id] else { return }
        window.frame = fitted(frame, window.minimum)
        window.zoomed = nil
        window.tiled = nil
        windows[id] = window
    }

    // Zoomed to `area`, or back to the frame it had before: a tiled window fills it and goes back to its tile.
    public mutating func zoom(by _: Seat, _ id: ID, area: Rect) {
        guard var window = windows[id] else { return }
        let back = window.zoomed
        window.zoomed = back == nil ? window.frame : nil
        window.frame = back ?? fitted(area, window.minimum)
        windows[id] = window
    }

    // In the tile `tile` at `frame`, not zoomed: the frame it had before it took a tile is kept for its return.
    public mutating func tile(by _: Seat, _ id: ID, _ tile: Layout.Tile, frame: Rect) {
        guard var window = windows[id] else { return }
        let before = window.tiled?.before ?? window.zoomed ?? window.frame
        window.tiled = (tile, before)
        window.zoomed = nil
        window.frame = fitted(frame, window.minimum)
        windows[id] = window
    }

    // Out of its tile, at the frame it had before it took one, or at `frame` where it is given.
    public mutating func untile(by _: Seat, _ id: ID, frame: Rect? = nil) {
        guard var window = windows[id], let tiled = window.tiled else { return }
        window.frame = fitted(frame ?? tiled.before, window.minimum)
        window.tiled = nil
        window.zoomed = nil
        windows[id] = window
    }

    // The desktop changed size: each window tiled or zoomed takes its tile of `area`, the tile area as it now stands,
    // or `area` itself, again, a zoomed one that is tiled going back, zoomed again, to its tile there, the frame it had
    // before kept; any other is at `reach(id, frame)`, its frame brought into reach.
    public mutating func retake(area: Rect, reach: (ID, Rect) -> Rect) {
        for id in ids {
            var window = windows[id]!
            defer { windows[id] = window }
            guard window.tiled != nil || window.zoomed != nil else {
                window.frame = fitted(reach(id, window.frame), window.minimum)
                continue
            }
            let tile = window.tiled.map { tiled in fitted(Layout.tileOf(tiled.tile, area: area), window.minimum) }
            if window.zoomed != nil, let tile { window.zoomed = tile }
            window.frame = window.zoomed != nil ? fitted(area, window.minimum) : tile!
        }
    }

    // The windows on `seat`'s screen, back to front, those of its space it did not minimize.
    public func viewOf(_ seat: Seat) -> [(id: ID, frame: Rect)] {
        guard let held = seats[seat] else { return [] }
        return orderOf(seat).filter { !held.minimized.contains($0) }.map { id in (id, windows[id]!.frame) }
    }

    public func keyOf(_ seat: Seat) -> ID? {
        seats[seat]?.key
    }

    // `seat`'s order of the windows in its space, back to front, minimized ones too; with `every`, of every window.
    public func orderOf(_ seat: Seat, every: Bool = false) -> [ID] {
        guard let held = seats[seat] else { return [] }
        return held.order.filter { id in every || windows[id]!.space == held.space }
    }

    // The space `seat` is in, or nil for no seat.
    public func spaceOfSeat(_ seat: Seat) -> Space? {
        seats[seat]?.space
    }

    // The space the window `id` is in, or nil for no window.
    public func spaceOf(_ id: ID) -> Space? {
        windows[id]?.space
    }

    // The windows in `space`, in the order they opened.
    public func windowsIn(_ space: Space) -> [ID] {
        ids.filter { windows[$0]!.space == space }
    }

    // The seats in `space`, in the order they sat.
    public func seatsIn(_ space: Space) -> [Seat] {
        seatOrder.filter { seats[$0]!.space == space }
    }

    public func isMinimized(_ seat: Seat, _ id: ID) -> Bool {
        seats[seat]?.minimized.contains(id) ?? false
    }

    // On some seat's screen: in the space of a seat that did not minimize it.
    public func isShown(_ id: ID) -> Bool {
        guard let window = windows[id] else { return false }
        return seats.values.contains { held in held.space == window.space && !held.minimized.contains(id) }
    }

    // The seats whose key window it is, in the order they sat.
    public func seatsOf(_ id: ID) -> [Seat] {
        seatOrder.filter { seats[$0]!.key == id }
    }

    // The least size the window takes.
    public func minimumOf(_ id: ID) -> Size? {
        windows[id]?.minimum
    }

    public func frameOf(_ id: ID) -> Rect? {
        windows[id]?.frame
    }

    public func isZoomed(_ id: ID) -> Bool {
        windows[id]?.zoomed != nil
    }

    // The tile it is in, zoomed or not, or nil.
    public func tileNameOf(_ id: ID) -> Layout.Tile? {
        windows[id]?.tiled?.tile
    }

    // The frame a seat set it to: the one it had before it took a tile, while tiled, the one zoom left, while zoomed,
    // or the frame.
    public func standardFrameOf(_ id: ID) -> Rect? {
        guard let window = windows[id] else { return nil }
        return window.tiled?.before ?? window.zoomed ?? window.frame
    }

    // MARK: - Private
    // The front-most window of `seat`'s order in its space it has not minimized becomes its key window.
    private mutating func next(_ seat: Seat) {
        guard let held = seats[seat], let id = orderOf(seat).last(where: { !held.minimized.contains($0) }) else {
            return
        }
        makeKey(by: seat, id)
    }

    // The seat's order with `id` right behind its key window, or in front where it has none.
    private func behindKey(_ held: Held, _ id: ID) -> [ID] {
        var order = held.order.filter { $0 != id }
        guard let key = held.key, let at = order.firstIndex(of: key) else { return order + [id] }
        order.insert(id, at: at)
        return order
    }

    private func fitted(_ frame: Rect, _ minimum: Size) -> Rect {
        Rect(x: frame.x, y: frame.y, width: max(frame.width, minimum.width), height: max(frame.height, minimum.height))
    }
}
