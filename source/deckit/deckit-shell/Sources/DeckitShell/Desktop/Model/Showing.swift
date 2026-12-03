//
//  Showing.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// On which seats' screens each view is. A view is open while its mod keeps it, and is on a seat's screen only where it
// was shown for that seat: for every seat, where nothing ties it to anyone's input, or by activation for the one seat
// its mod acts for each time it shows or toggles it, one view a seat, which is put away for a seat again. A view holds
// the keyboard of every seat it is shown for by activation, of any number at once, from the time it is shown for the
// seat until it is put away for it. Views are named by their ids, seats by the tokens the caller keeps.
public struct Showing<Seat: Hashable, View: Hashable> {
    // MARK: - Property
    // Each seat in the order it sat, and the view shown for it by activation, or nil.
    private var seats: [(seat: Seat, shown: View?)] = []
    // Each view open, and whether it is shown for every seat.
    private var views: [View: Bool] = [:]

    // MARK: - Initializer
    public init() {}

    // MARK: - Public
    public mutating func addSeat(_ seat: Seat) {
        if index(seat) == nil { seats.append((seat, nil)) }
    }

    // A seat leaves: the view shown for it is put away for it.
    public mutating func removeSeat(_ seat: Seat) {
        seats.removeAll { $0.seat == seat }
    }

    // A view opens: with `activates` false it is shown for every seat, as nothing ties it to anyone's input; else for
    // `seat`, the one its mod acts for, as show has it.
    public mutating func open(_ view: View, activates: Bool = true, seat: Seat? = nil) {
        views[view] = !activates
        if activates { show(view, seat) }
    }

    // A view closes: it is on no screen.
    public mutating func close(_ view: View) {
        guard views.removeValue(forKey: view) != nil else { return }
        for at in seats.indices where seats[at].shown == view { seats[at].shown = nil }
    }

    // Shown for `seat`, the one its mod acts for, and for no seat where that is nil: the view the seat had is put away
    // for it, one a seat, and the seat's keyboard is this view's. Every other seat's screen and keyboard are left as
    // they are.
    public mutating func show(_ view: View, _ seat: Seat?) {
        guard views[view] != nil, let seat, let at = index(seat) else { return }
        seats[at].shown = view
    }

    // For `seat`, the one its mod acts for: put away where it is shown for it by activation, shown where it is not.
    // Every other seat's screen is left as it is.
    public mutating func toggle(_ view: View, _ seat: Seat?) {
        guard views[view] != nil else { return }
        if let seat, of(seat) == view { putAway(seat) } else { show(view, seat) }
    }

    // The view shown for `seat` by activation is put away for it, the seat's keyboard its no more: as a window becomes
    // the seat's key window, at Escape the view left unhandled, at Close Window, and as the seat begins to follow
    // another. Answers whether one was.
    @discardableResult
    public mutating func putAway(_ seat: Seat) -> Bool {
        guard let at = index(seat), seats[at].shown != nil else { return false }
        seats[at].shown = nil
        return true
    }

    // The seat pressed down: its view is put away unless the press spares it, `spared` the views it is in, in what they
    // present over themselves, or on the anchor of. Answers whether one was.
    @discardableResult
    public mutating func pressed(_ seat: Seat, spared: [View] = []) -> Bool {
        guard let view = of(seat), !spared.contains(view) else { return false }
        return putAway(seat)
    }

    // The view's anchor went: it is put away for every seat it was shown for by activation. Answers whether it was for
    // any.
    @discardableResult
    public mutating func unanchored(_ view: View) -> Bool {
        let had = seatsOf(view)
        for seat in had { putAway(seat) }
        return !had.isEmpty
    }

    // The view shown for `seat` by activation, which holds its keyboard, or nil.
    public func of(_ seat: Seat) -> View? {
        index(seat).flatMap { seats[$0].shown }
    }

    // The seats the view is shown for by activation, whose keyboard it holds, in the order they sat.
    public func seatsOf(_ view: View) -> [Seat] {
        seats.filter { $0.shown == view }.map(\.seat)
    }

    // Whether the view is on `seat`'s screen: shown for every seat, or for it.
    public func isOn(_ seat: Seat, _ view: View) -> Bool {
        index(seat) != nil && (views[view] == true || of(seat) == view)
    }

    // `views`, those on the screen of `seat` in the order they opened, as they lie there from the bottom: the one shown
    // for it by activation, which the seat asked for, over those shown for every seat.
    public func stackedOn(_ seat: Seat?, _ views: [View]) -> [View] {
        let own = seat.flatMap(of)
        return views.filter { $0 != own } + views.filter { $0 == own }
    }

    // Whether the view is on some seat's screen.
    public func isShown(_ view: View) -> Bool {
        seats.contains { isOn($0.seat, view) }
    }

    // MARK: - Private
    private func index(_ seat: Seat) -> Int? {
        seats.firstIndex { $0.seat == seat }
    }
}
