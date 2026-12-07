//
//  ShellSpaces.swift
//  DeckitShell
//
//  Created by JSilver on 12/5/26.
//

import Foundation
import Deck
import DeckitSystem
import DeckitWire

// What a principal with deckit.spaces knows of the spaces and does to them (deckit-sdk/shell/spaces). Each request
// answers the spaces once it is done, a seat in them told under the id a principal with deckit.seats knows it by; what
// it asks is done whichever seat's press made it ask, `go` for the seat the principal acts for.
@MainActor
final class ShellSpaces {
    // MARK: - Property
    // How many changes of the spaces a page was told of the shell's own accord and has not yet taken: a page takes one
    // once its every listener heard it, and a page gone takes none.
    private(set) var untaken = 0

    private let desktop: Desktop
    private let idOf: (String) -> String? // the id a seat of the shell's id is told under
    private let modOf: (any Page) -> String? // the mod whose page it is
    private var channels: LayerChannels?
    private var pages: [ObjectIdentifier: any Page] = [:] // the pages told each change

    // MARK: - Initializer
    init(desktop: Desktop, idOf: @escaping (String) -> String?, modOf: @escaping (any Page) -> String?) {
        self.desktop = desktop
        self.idOf = idOf
        self.modOf = modOf
    }

    // MARK: - Public
    func bind(_ channels: LayerChannels) throws {
        self.channels = channels
        try answer(Channels.ShellSpaces.read) { _, _ in }
        try channels.answer(Channels.ShellSpaces.watch) { [weak self] _, page in
            guard let self else { throw CallError("the shell has ended") }
            let key = ObjectIdentifier(page)
            if pages[key] == nil {
                channels.whenEnds(page) { [weak self] _ in self?.pages[key] = nil }
            }
            pages[key] = page
            return .null
        }
        try answer(Channels.ShellSpaces.add) { [desktop] payload, _ in
            desktop.addSpace(payload["name"]?.string ?? "")
        }
        try answer(Channels.ShellSpaces.remove) { [desktop] payload, _ in
            let space = try Self.found(desktop, payload["space"])
            guard desktop.removeSpace(space) else {
                throw Self.refusal("REFUSED", "the one space there is is not removed")
            }
        }
        try answer(Channels.ShellSpaces.rename) { [desktop] payload, _ in
            try desktop.renameSpace(Self.found(desktop, payload["space"]), payload["name"]?.string ?? "")
        }
        try answer(Channels.ShellSpaces.setBackground) { [desktop] payload, _ in
            try desktop.setBackground(Self.found(desktop, payload["space"]), payload["background"]?.string)
        }
        try answer(Channels.ShellSpaces.reorder) { [desktop] payload, _ in
            guard case let .array(given)? = payload["spaces"] else {
                throw Self.refusal("INVALID_ARGUMENT", "no order is given")
            }
            let ids = try given.map { id in try Self.found(desktop, id) }
            guard Set(ids).count == ids.count else {
                throw Self.refusal("INVALID_ARGUMENT", "the order holds an id twice")
            }
            guard ids.count == desktop.spacesNow().spaces.count else {
                throw Self.refusal("NOT_FOUND", "the order does not hold every space's id")
            }
            desktop.reorderSpaces(ids)
        }
        try answer(Channels.ShellSpaces.go) { [desktop, modOf] payload, page in
            try desktop.go(modOf(page) ?? "", to: Self.found(desktop, payload["space"]))
        }
        try answer(Channels.ShellSpaces.moveWindow) { [desktop] payload, _ in
            let space = try Self.found(desktop, payload["space"])
            let window = payload["window"]?.finite.map { number in Int(number) }
            guard let window, desktop.moveWindow(window, to: space) else {
                throw Self.refusal("NOT_FOUND", "no normal window \(window.map(String.init) ?? "") is open")
            }
        }
        desktop.onSpacesChange { [weak self] in
            guard let self else { return }
            for page in pages.values { tell(page) }
        }
    }

    // MARK: - Private
    // `channel` answered by what `change` does, then the spaces as a principal is told them.
    private func answer<Done>(
        _ channel: Channel,
        _ change: @escaping @MainActor ([JSONName: JSONValue], any Page) throws -> Done
    ) throws {
        try channels?.answer(channel) { [weak self] payload, page in
            guard let self else { throw CallError("the shell has ended") }
            _ = try change(payload, page)
            return told()
        }
    }

    // The spaces as a principal is told them.
    private func told() -> JSONValue {
        let now = desktop.spacesNow()
        return .object([
            "spaces": .array(now.spaces.map { space in
                .object([
                    "id": .string(space.id),
                    "name": .string(space.name),
                    "background": space.background.map(JSONValue.string) ?? .null,
                    "seats": .array(space.seats.compactMap(idOf).map(JSONValue.string)),
                    "windows": .array(space.windows.map { window in
                        .object([
                            "id": .number(Double(window.id)),
                            "mod": .string(window.mod),
                            "frame": .object([
                                "x": .number(window.frame.x),
                                "y": .number(window.frame.y),
                                "width": .number(window.frame.width),
                                "height": .number(window.frame.height)
                            ])
                        ])
                    })
                ])
            }),
            "size": .object(["width": .number(now.size.width), "height": .number(now.size.height)])
        ])
    }

    // The id `space` names, refused NOT_FOUND where it is no space's.
    private static func found(_ desktop: Desktop, _ space: JSONValue?) throws -> String {
        guard let id = space?.string, desktop.hasSpace(id) else {
            throw refusal("NOT_FOUND", "no space has the id \(space?.string ?? "")")
        }
        return id
    }

    private static func refusal(_ kind: String, _ message: String) -> CallError {
        CallError(message, kind: kind, stage: "call")
    }

    private func tell(_ page: any Page) {
        guard let channels else { return }
        untaken += 1
        Task { [weak self] in
            _ = try? await channels.ask(page, on: Channels.ShellSpaces.changed)
            self?.untaken -= 1
        }
    }
}
