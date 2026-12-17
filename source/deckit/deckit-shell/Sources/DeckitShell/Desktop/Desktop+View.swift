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
    // The rects the mod of the window or panel window `id` names in its content, in place of those it told before:
    // kept while the window is open, each standing on the stage where the window's content is (Anchored.standingOf).
    public func setAnchors(_ id: Int, _ told: [Anchor]) {
        guard windows[id] != nil || panel(id) != nil, anchors[id] ?? [] != told else { return }
        anchors[id] = told
        update()
    }

    // Whether a view of the mod `mod` is refused the anchor `name`: some window tells it, for another mod.
    public func refusesAnchor(_ mod: String, _ name: Anchor.Name) -> Bool {
        Anchored.isForeign(Anchored.toldBy(openedNow().opened), name, asker: mod)
    }

    // The view `id` shown for the seat its mod acts for, and for none where it acts for none.
    public func show(_ id: Int) {
        shownBy(id) { showing.show(id, $0) }
    }

    // The view `id`, for the seat its mod acts for: put away where it is shown for it by activation, else shown.
    public func toggle(_ id: Int) {
        shownBy(id) { showing.toggle(id, $0) }
    }

    // The local seat's press in the panel window `id`, at `point` in its content where it is known: its input reached
    // the window's mod, it takes the keyboard from an overlay window, which resigns key, unless it lies on the
    // overlay's own anchor, and a view shown for the seat by activation is put away unless it is this one.
    public func pressPanel(_ id: Int, at point: Point? = nil) {
        guard let panel = panel(id) else { return }
        activation.input(Self.local, panel.mod)
        takeFromOverlay(pressing: id, at: point)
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

    // A view under an anchor that stands nowhere put away, and the view of each seat whose key window changed since
    // the views were settled last put away for it.
    func settleViews() {
        if panels.contains(where: { $0.anchor != nil }) {
            let frames = Anchored.standingOf(bounds, openedNow().opened).frames
            for panel in panels where panel.anchor != nil && frames[panel.id] == nil { showing.unanchored(panel.id) }
        }
        var keys: [String: Int] = [:]
        for seat in manager.seatOrder {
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
            !panel.isView || seat.map { showing.isOn($0, panel.id) } ?? showing.isShown(panel.id)
        }
        let order = showing.stackedOn(seat, placed.map(\.panel.id))
        return order.compactMap { id in placed.first { $0.panel.id == id } }
    }

    // The views a press at the stage's `point` spares: each whose anchor stands there; none for no point.
    func underAnchorAt(_ point: Point?) -> [Int] {
        guard let point, panels.contains(where: { $0.anchor != nil }) else { return [] }
        let on = Anchored.standingOf(bounds, openedNow().opened).anchors.filter { $0.rect.contains(point) }
        return panels.filter { panel in
            on.contains { $0.owner == panel.anchor?.mod && $0.id == panel.anchor?.id && $0.mod == panel.mod }
        }.map(\.id)
    }

    // The stage and the desktop on it, as Anchored places a view by them.
    var bounds: Anchored.Bounds {
        Anchored.Bounds(stage: stage.size, desktop: area)
    }

    // The windows and the panel windows in the order they opened, each as Anchored.standingOf takes it, and `edged`,
    // the frame of each panel window in the bar by its id. The content of a panel window in the bar is at its frame; a
    // normal window's is where it rests, while some seat has it on screen.
    func openedNow() -> (edged: [Int: Rect], opened: [Anchored.Window<Int>]) {
        let atEdge = panels.filter { !$0.isView }
        let frames = Layout.panelsIn(atEdge.map(\.size), width: stage.size.width, bar: bar)
        let edged = Dictionary(uniqueKeysWithValues: zip(atEdge.map(\.id), frames))
        let told = { (id: Int) in self.anchors[id] ?? [] }
        let normal = windows.map { id, window in
            let frame = manager.isShown(id) ? manager.frameOf(id) : nil
            let content = frame.map { Layout.contentOf($0, bar: window.bar) }
            return Anchored.Window(id: id, mod: window.mod, anchors: told(id), content: content)
        }
        let paneled = panels.map { panel in
            Anchored.Window(
                id: panel.id,
                mod: panel.mod,
                anchors: told(panel.id),
                content: edged[panel.id],
                anchor: panel.anchor,
                place: panel.place,
                size: panel.size
            )
        }
        return (edged, (normal + paneled).sorted { $0.id < $1.id })
    }

    // MARK: - Private
    private func shownBy(_ id: Int, _ rule: (String?) -> Void) {
        guard let panel = panels.first(where: { $0.id == id }), panel.isView else { return }
        rule(activation.causeOf(panel.mod))
        update()
    }
}
