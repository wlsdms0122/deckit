//
//  ShellWeb.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import Foundation
import Deck
import DeckitWire

// `shell.web`, the mod's web pages: each opened by `web-window` in one of its sessions and held under the id the
// shell answers, its changes heard on the shell's web channels until it closes or the lifecycle ends.
@MainActor
public final class ShellWeb {
    // MARK: - Property
    private weak var handle: DeckitHandle?
    private(set) var pages: [Int: WebPage] = [:]
    // What the shell told of pages whose ids are not answered yet, by id, handed on as each is held.
    private var early: [Int: [WebNotice]] = [:]
    // A page laid in the mod's window, by the window's id, was pressed.
    var onPressed: ((Int) -> Void)?

    // MARK: - Initializer
    init(_ handle: DeckitHandle?) {
        self.handle = handle
    }

    // MARK: - Lifecycle
    // What the shell tells of a page, each `{ id, ... }`, goes to the page `id`, kept until it is held where its id is
    // not answered yet; a window it opened is held as a page of the same session before that page hears of it.
    func heard(_ channel: String, _ body: JSONValue) {
        guard case let .object(members) = body, case let .number(number)? = members["id"] else { return }
        guard let page = pages[Int(number)] else {
            early[Int(number), default: []].append(WebNotice(channel: channel, body: body))
            return
        }
        switch channel {
        case Channels.WebEngine.changed.name:
            page.changed(members["state"])

        case Channels.WebEngine.found.name:
            page.found(members)

        case Channels.WebEngine.asking.name:
            page.asked(members)

        case Channels.WebEngine.refused.name:
            page.refused(members["certificate"])

        case Channels.WebEngine.notified.name:
            page.notified(members)

        case Channels.WebEngine.leaving.name:
            Task { await page.leaving(members) }

        case Channels.WebEngine.opening.name:
            guard let opening = WebOpening(members) else { return }
            let opened = opening.page.map { id in adopt(id, session: page.session) }
            Task { await page.opening(opened, opening) }

        case Channels.WebEngine.saving.name:
            Task { await page.saving(members) }

        case Channels.WebEngine.pressed.name:
            if let window = page.window { onPressed?(window) }

        case Channels.WebEngine.closed.name:
            pages[page.id] = nil
            page.closed()

        default:
            break
        }
    }

    // What it opened, closed as the lifecycle ends.
    func end() {
        let open = pages.values
        pages = [:]
        early = [:]
        for page in open {
            try? page.close()
            page.closed()
        }
    }

    // The page `id` held, its calls told through the handle, then told what the shell told of it before.
    func adopt(_ id: Int, session: String) -> WebPage {
        let page = WebPage(
            id: id,
            session: session,
            tell: { [weak self] channel, body in
                guard let handle = self?.handle else {
                    throw DeckitError.call("ENDED", "the handle's lifecycle has ended")
                }
                try handle.tell(channel, body)
            },
            elsewhere: { [weak self] url, activates in
                guard let handle = self?.handle else {
                    throw DeckitError.call("ENDED", "the handle's lifecycle has ended")
                }
                try await handle.openExternal(url, activates: activates)
            }
        )
        pages[id] = page
        for notice in early.removeValue(forKey: id) ?? [] {
            heard(notice.channel, notice.body)
        }

        return page
    }

    // MARK: - Public
    // A page of the mod's session `session` at `url`, or blank for an empty one, titled `title` where it is shown.
    public func page(session: WebSession, url: String = "", title: String = "") async throws -> WebPage {
        guard let handle else { throw DeckitError.call("ENDED", "the handle's lifecycle has ended") }
        let answer = try await handle.ask(
            Channels.WebEngine.window,
            ["name": .string(session.name), "url": .string(url), "title": .string(title)]
        )
        guard case let .number(id) = answer else {
            throw DeckitError.call("UNAVAILABLE", "web.page: the shell answered no page")
        }

        return adopt(Int(id), session: session.name)
    }

    // A page of the mod's session `session` at `url`, or blank for an empty one, laid in a window of the mod's by a
    // `DeckitWebView` and hidden until then.
    public func view(session: WebSession, url: String = "") async throws -> WebPage {
        guard let handle else { throw DeckitError.call("ENDED", "the handle's lifecycle has ended") }
        let answer = try await handle.ask(
            Channels.WebEngine.show,
            ["name": .string(session.name), "url": .string(url)]
        )
        guard case let .number(id) = answer else {
            throw DeckitError.call("UNAVAILABLE", "web.view: the shell answered no page")
        }

        return adopt(Int(id), session: session.name)
    }

    // MARK: - Private
}
