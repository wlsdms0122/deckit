//
//  Desktop+Read.swift
//  DeckitShell
//
//  Created by JSilver on 12/5/26.
//

import Foundation

// What a reading takes of the desktop, read only: its size, the seats in the order they sat, a seat's windows front
// to back, the panel windows, of a normal window its bar, its title and the dialog up last, and the pages a window
// shows.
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
    public struct WindowFact {
        public let id: Int
        let panel: Bool
        public let mod: String
        let edge: String?
        public let frame: Rect
        public let key: [String]
        public let minimized: Bool
        let zoomed: Bool
        let tile: String?
        let bar: Layout.Bar?
        public let title: String
    }

    // A page a window shows: the part of the window it is, a child's mod, where it lies on the desktop, and the seats
    // whose keys go to it, in the order they sat.
    public struct PageFact {
        public let page: any StagePage
        public let part: String
        let name: String?
        public let rect: Rect
        let typing: [String]
    }

    // MARK: - Property
    var sizeRead: Size { stage.size }

    // The seats in the space `seat` is in, or every seat for nil, in the order they sat.
    func seatsRead(_ seat: String? = nil) -> [SeatFact] {
        let seats = seat.map { manager.spaceOfSeat($0).map(manager.seatsIn) ?? [] } ?? manager.seatOrder
        return seats.map { seat in
            SeatFact(
                id: seat,
                name: names[seat] ?? seat,
                colour: colours.of(seat),
                at: hands[seat]?.pointer,
                key: manager.keyOf(seat)
            )
        }
    }

    // The panel windows on `seat`'s screen.
    public func panelsRead(_ seat: String) -> [WindowFact] {
        panelsStanding(seat).map { panel, frame in
            WindowFact(
                id: panel.id,
                panel: true,
                mod: panel.mod,
                edge: panel.isView ? nil : "top",
                frame: frame,
                key: showing.seatsOf(panel.id),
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
    public func windowsRead(_ seat: String) -> [WindowFact] {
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
            key: manager.seatsOf(id).filter { seat in showing.of(seat) == nil },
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

    // The pages the normal window or panel window `id` shows: its content, the children its mod's regions lay in it,
    // each named by its mod, then the overlays over them: of its mod's page where it is the page's front window, laid
    // at its frame, or over the stage for a panel window, then of its content, at its rect, or over the stage for a
    // panel window, then of each child. A floating window shows its content, then the overlay of each page its stage
    // lays, at its frame.
    public func pagesRead(_ id: Int) -> [PageFact] {
        if let floating = floatingPage(id) {
            let frame = floatingRead().first { $0.id == id }?.frame ?? floating.frame
            let content = PageFact(
                page: floating.page,
                part: "content",
                name: nil,
                rect: frame,
                typing: typingIn(floating.page, of: id)
            )
            let over = floatingLaid(id).compactMap { layer -> PageFact? in
                guard case let .page(page, _, _, _, _, _) = layer, let one = overlay.surfaceOver(page) else {
                    return nil
                }
                return PageFact(page: one, part: "overlay", name: nil, rect: frame, typing: [])
            }
            return [content] + over
        }
        let panel = panelsStanding().first { $0.panel.id == id }
        let window = windows[id]
        guard let mod = window?.mod ?? panel?.panel.mod,
            let frame = manager.frameOf(id) ?? panel?.frame,
            let rect = window.map({ one in Layout.contentOf(frame, bar: one.bar) }) ?? panel?.frame
        else { return [] }
        let content = (window?.content ?? panel?.panel.content).map { one in
            PageFact(page: one, part: "content", name: nil, rect: rect, typing: typingIn(one, of: id))
        }
        let laidIn = children(mod).filter { $0.window == id }.map { one in
            let at = Rect(x: rect.x + one.rect.x, y: rect.y + one.rect.y, width: one.rect.width,
                          height: one.rect.height).rounded()
            return PageFact(page: one.page, part: "child", name: one.child, rect: at,
                            typing: typingIn(one.page, of: id))
        }
        let front = (window?.page ?? panel?.panel.page).flatMap { page in frontOf(page) == id ? page : nil }
        let laid = front.map { page in
            [(page: page as AnyObject, rect: window == nil ? Rect(x: 0, y: 0, size: stage.size) : frame)]
        } ?? []
        let contentLaid = content.map { one in
            [(page: one.page as AnyObject, rect: window == nil ? Rect(x: 0, y: 0, size: stage.size) : one.rect)]
        } ?? []
        let pagesLaid = laid + contentLaid + laidIn.map { one in (page: one.page as AnyObject, rect: one.rect) }
        let overlays = pagesLaid.compactMap { page, rect in
            overlay.surfaceOver(page).map { one in
                PageFact(page: one, part: "overlay", name: nil, rect: rect, typing: [])
            }
        }

        return [content].compactMap { $0 } + laidIn + overlays
    }

    // The normal window or panel window that shows `page`, and how it shows it, or nil.
    func pageRead(_ page: AnyObject) -> (window: Int, fact: PageFact)? {
        for id in windows.keys.sorted() + panelsStanding().map(\.panel.id) + floatingRead().map(\.id) {
            if let fact = pagesRead(id).first(where: { one in one.page === page }) { return (id, fact) }
        }
        return nil
    }

    // Whether a normal window, a panel window or an overlay window shows `page` as its content or lays it, or, for an
    // overlay that shows anything, lays the page it is over: a page shown, or a mod's page at its front window.
    func shows(_ page: AnyObject) -> Bool {
        let owner = overlay.ownerOf(page)
        if owner !== page { return overlay.surfaceOver(owner) === page && (frontOf(owner) != nil || shows(owner)) }
        if let page = page as? any StagePage, windowAt(page) != nil { return true }
        if floatingRead().contains(where: { one in floatingPage(one.id)?.page === page }) { return true }

        return panels.contains { panel in panel.content === page }
    }

    // The seats whose keys go to `page` of the normal window `id`: the local seat's to every page of its key window,
    // another seat's to the page it pressed last there, or to the content.
    private func typingIn(_ page: any StagePage, of id: Int) -> [String] {
        guard let content = windows[id]?.content else { return [] }
        return manager.seatOrder.filter { seat in
            guard seat != Self.local else { return isKey(id, for: seat) }
            guard keyContent(seat)?.window == id else { return false }
            let keys = hands[seat]?.keys
            return (keys?.window == id ? keys?.page : content) === page
        }
    }
}
