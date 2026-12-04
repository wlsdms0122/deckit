//
//  Desktop+Read.swift
//  DeckitShell
//
//  Created by JSilver on 12/5/26.
//

import Foundation

// What a reading takes of the desktop, read only: its size, the seats in the order they sat, a seat's windows front
// to back, the panel windows, and of a normal window its bar, its title and the dialog up last.
extension Desktop {
    // A seat as it is read: its user's name, its colour's name, where its pointer is, and its key window.
    struct SeatFact {
        let id: String
        let name: String
        let colour: String?
        let at: Point?
        let key: Int?
    }

    // A window or a panel window as it is read: `edge` a panel window's in the bar, `key` the seats whose keyboard it
    // holds in the order they sat, and `bar` and `title` a normal window's.
    struct WindowFact {
        let id: Int
        let panel: Bool
        let mod: String
        let edge: String?
        let frame: Rect
        let key: [String]
        let minimized: Bool
        let zoomed: Bool
        let tile: String?
        let bar: Layout.Bar?
        let title: String
    }

    // MARK: - Property
    var sizeRead: Size { stage.size }

    var seatsRead: [SeatFact] {
        manager.seatsIn(Self.space).map { seat in
            SeatFact(
                id: seat,
                name: names[seat] ?? seat,
                colour: colours.of(seat),
                at: hands[seat]?.pointer,
                key: manager.keyOf(seat)
            )
        }
    }

    var panelsRead: [WindowFact] {
        panelsStanding().map { panel, frame in
            WindowFact(
                id: panel.id,
                panel: true,
                mod: panel.mod,
                edge: panel.place == nil ? "top" : nil,
                frame: frame,
                key: manager.seatsOf(panel.id),
                minimized: false,
                zoomed: false,
                tile: nil,
                bar: nil,
                title: ""
            )
        }
    }

    // MARK: - Public
    // The normal windows in the order of `seat`, front to back, those it minimized too.
    func windowsRead(_ seat: String) -> [WindowFact] {
        manager.orderOf(seat).reversed().compactMap { id in windowRead(id, for: seat) }
    }

    // The normal window `id` as `seat` reads it, or nil for none.
    func windowRead(_ id: Int, for seat: String) -> WindowFact? {
        guard let window = windows[id], let frame = manager.frameOf(id) else { return nil }
        return WindowFact(
            id: id,
            panel: false,
            mod: window.mod,
            edge: nil,
            frame: frame,
            key: manager.seatsOf(id),
            minimized: manager.isMinimized(seat, id),
            zoomed: manager.isZoomed(id),
            tile: manager.tileNameOf(id)?.rawValue,
            bar: window.bar,
            title: window.title
        )
    }

    // The dialog up last in the normal window `id`, or nil.
    func dialogRead(_ id: Int) -> Dialog<Int, Int>? {
        windows[id] == nil ? nil : dialogs.inWindow(id).last
    }

    // Whether a normal window or a panel window shows `page` as its content or lays it.
    func shows(_ page: AnyObject) -> Bool {
        if let page = page as? any StagePage, windowAt(page) != nil { return true }

        return panels.contains { panel in panel.content === page }
    }
}
