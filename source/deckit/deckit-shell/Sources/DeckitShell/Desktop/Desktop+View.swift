//
//  Desktop+View.swift
//  DeckitShell
//
//  Created by JSilver on 12/5/26.
//

import Foundation

// Which seats' screens a view is on: a panel window in the bar stands for every seat, a view only for the seats it is
// shown for (Showing), by activation for the seat its mod acts for.
extension Desktop {
    // MARK: - Public
    // The view `id` shown for the seat its mod acts for, and for none where it acts for none.
    public func show(_ id: Int) {
        shownBy(id) { showing.show(id, $0) }
    }

    // The view `id`, for the seat its mod acts for: put away where it is shown for it by activation, else shown.
    public func toggle(_ id: Int) {
        shownBy(id) { showing.toggle(id, $0) }
    }

    // The local seat's press in the panel window `id`: its input reached the window's mod, and a view shown for the
    // seat by activation is put away unless it is this one.
    public func pressPanel(_ id: Int) {
        guard let panel = panel(id) else { return }
        activation.input(Self.local, panel.mod)
        _ = showing.pressed(Self.local, spared: [id])
        update()
    }

    // The view shown for `seat` by activation put away for it, its keyboard back with its key window. Answers whether
    // one was.
    func putAway(_ seat: String) -> Bool {
        guard showing.putAway(seat) else { return false }
        update()
        return true
    }

    // Escape with no modifier, left unhandled by the page `seat` typed in: the view that holds the seat's keyboard is
    // put away for it. Answers whether it was.
    func escaped(_ code: String, plain: Bool, by seat: String) -> Bool {
        code == "Escape" && plain && putAway(seat)
    }

    // The view of each seat whose key window changed since the views were settled last put away for it.
    func settleViews() {
        var keys: [String: Int] = [:]
        for seat in manager.seatsIn(Self.space) {
            let key = manager.keyOf(seat)
            if let key, key != lastKey[seat] { _ = showing.putAway(seat) }
            keys[seat] = key
        }
        lastKey = keys
    }

    // The panel windows on `seat`'s screen, or on any seat's where nil.
    public func panelsNow(_ seat: String? = nil) -> [Seen] {
        panelsStanding(seat).map { panel, frame in
            Seen(id: panel.id, mod: panel.mod, name: panel.name, frame: frame, key: false, minimized: false)
        }
    }

    // The panel windows on `seat`'s screen, or on any seat's where nil, each at its frame: those in the bar in the
    // order they opened, then the views as they lie there from the bottom.
    func panelsStanding(_ seat: String? = nil) -> [(panel: Panel, frame: Rect)] {
        let placed = panelsPlaced().filter { panel, _ in
            panel.place == nil || seat.map { showing.isOn($0, panel.id) } ?? showing.isShown(panel.id)
        }
        let order = showing.stackedOn(seat, placed.map(\.panel.id))
        return order.compactMap { id in placed.first { $0.panel.id == id } }
    }

    // MARK: - Private
    private func shownBy(_ id: Int, _ rule: (String?) -> Void) {
        guard let panel = panels.first(where: { $0.id == id }), panel.place != nil else { return }
        rule(activation.causeOf(panel.mod))
        update()
    }
}
