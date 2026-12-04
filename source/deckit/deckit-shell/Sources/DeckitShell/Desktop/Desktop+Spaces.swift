//
//  Desktop+Spaces.swift
//  DeckitShell
//
//  Created by JSilver on 12/5/26.
//

import Foundation
import Deck
import DeckitSystem

// The spaces of the desktop: the space each window and each seat is in is the window manager's, the spaces themselves
// `spaces`, kept by `spacesKey` and read once the state is, before a window opens or a seat sits in one.
extension Desktop {
    // The spaces in their order, each with the seats in it in the order they sat and its normal windows in the order
    // they opened, and the size of the desktop each is.
    public struct SpacesNow: Equatable, Sendable {
        public struct Window: Equatable, Sendable {
            public let id: Int
            public let mod: String
            public let frame: Rect
        }

        public struct Space: Equatable, Sendable {
            public let id: String
            public let name: String
            public let background: String?
            public let seats: [String]
            public let windows: [Window]
        }

        public let size: Size
        public let spaces: [Space]
    }

    // MARK: - Property
    static let spacesKey = "spaces"

    // The space the host window shows: the one the seat whose view it shows is in.
    public var shownSpace: Spaces.Space? {
        let id = manager.spaceOfSeat(followed ?? Self.local)
        return spaces.list.first { space in space.id == id }
    }

    // MARK: - Public
    public func spacesNow() -> SpacesNow {
        readSpaces()
        let list = spaces.list.map { space in
            SpacesNow.Space(
                id: space.id,
                name: space.name,
                background: space.background,
                seats: manager.seatsIn(space.id),
                windows: manager.windowsIn(space.id).compactMap { id in
                    guard let window = windows[id], let frame = manager.frameOf(id) else { return nil }
                    return SpacesNow.Window(id: id, mod: window.mod, frame: frame)
                }
            )
        }
        return SpacesNow(size: stage.size, spaces: list)
    }

    public func hasSpace(_ id: String) -> Bool {
        readSpaces()
        return spaces.has(id)
    }

    // Heard once for each change of what spacesNow answers: answers its off.
    @discardableResult
    public func onSpacesChange(_ listener: @escaping () -> Void) -> () -> Void {
        listened += 1
        let key = listened
        spaceListeners[key] = listener

        return { [weak self] in self?.spaceListeners[key] = nil }
    }

    // A space named `name`, last in the order: answers its id.
    @discardableResult
    public func addSpace(_ name: String) -> String {
        spaced { spaces.add(name) }
    }

    // The space `id` is no more, its windows and seats sent to the space before it, or after it where it is first:
    // answers false for the one space there is.
    @discardableResult
    public func removeSpace(_ id: String) -> Bool {
        spaced {
            guard let to = spaces.remove(id) else { return false }
            manager.moveSpace(from: id, to: to)
            return true
        }
    }

    public func renameSpace(_ id: String, _ name: String) {
        spaced { spaces.rename(id, name) }
    }

    public func setBackground(_ id: String, _ background: String?) {
        spaced { spaces.setBackground(id, background) }
    }

    public func reorderSpaces(_ ids: [String]) {
        spaced { spaces.reorder(ids) }
    }

    // The seat `mod` acts for, or the local seat where it acts for none, goes to the space `id`.
    public func go(_ mod: String, to id: String) {
        spaced { manager.go(by: activation.causeOf(mod) ?? Self.local, to: id) }
    }

    // The normal window `id` goes to the space `space`: answers false for no normal window open.
    @discardableResult
    public func moveWindow(_ id: Int, to space: String) -> Bool {
        spaced {
            guard windows[id] != nil else { return false }
            manager.moveWindow(id, to: space)
            return true
        }
    }

    // The kept spaces, read once the state is: a seat or a window in a space not kept goes to the first kept.
    func readSpaces() {
        guard !spacesRead, state.isRead else { return }
        spacesRead = true
        let kept = state.read(Self.spacesKey).flatMap { value in
            try? JSONDecoder().decode(Spaces.Kept.self, from: JSONEncoder().encode(value))
        }
        let before = spaces
        spaces = Spaces(kept)
        for space in before.list where !spaces.has(space.id) {
            manager.moveSpace(from: space.id, to: spaces.first)
        }
    }

    // `seat` goes to the space `step` from its own in the order, where there is one.
    func toSpace(_ seat: String, _ step: Int) {
        guard let from = manager.spaceOfSeat(seat), let to = spaces.beside(from, step) else { return }
        manager.go(by: seat, to: to)
        update()
    }

    // Each listener hears that what spacesNow answers changed, once for a change.
    func tellSpaces() {
        let now = spacesNow()
        guard now != spacesTold else { return }
        spacesTold = now
        for listener in spaceListeners.values { listener() }
    }

    // MARK: - Private
    // `change()` done on the spaces or the windows and seats in them, then the spaces kept and the desktop laid again:
    // answers what `change()` did.
    private func spaced<Done>(_ change: () -> Done) -> Done {
        readSpaces()
        let done = change()
        if let kept = try? JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(spaces.kept)) {
            Task { [state] in try? await state.write(Self.spacesKey, kept) }
        }
        update()
        return done
    }
}
