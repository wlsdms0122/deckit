//
//  Dialogs.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck

// What a page asks and waits on, its dialog, as deckit keeps it: answered through what the machine hands, one a page at
// a time, and refused at once for a mod's own page and a page that runs no mod, which ask nothing of a seat. One up is
// withdrawn and refused as its page closes, loads another document, or its process ends.
@MainActor
public final class Dialogs {
    // MARK: - Property
    private struct Up {
        let page: any Page
        let kind: String
        let settle: (JSONValue?) -> Void
        let off: @MainActor () -> Void
    }

    private struct Served {
        let whose: (any Page) -> PageOwner?
        let asked: (AskedDialog) -> Void
        let withdrawn: (Int) -> Void
    }

    private let core: Core
    private let identity: Identity
    private let machine: any MachineDialogs
    private var up: [Int: Up] = [:]
    // A page -> the ask of its dialog up.
    private var asking: [ObjectIdentifier: Int] = [:]
    private var served: Served?
    private var sequence = 0

    // MARK: - Initializer
    public init(core: Core, identity: Identity, machine: any MachineDialogs) {
        self.core = core
        self.identity = identity
        self.machine = machine
    }

    // MARK: - Public
    // Before any page loads: every page's dialog comes here.
    public func start() {
        machine.dialogs { [weak self] page, dialog in await self?.heard(page, dialog) }
    }

    // What shows the dialogs, once: `whose(page)` names the mod whose window content or web page a page is, or nil for
    // none, `asked(dialog)` is told each dialog up, and `withdrawn(ask)` as it is no longer up, answered, refused or
    // withdrawn. Until it is served, every dialog is refused.
    public func serve(
        whose: @escaping (any Page) -> PageOwner?,
        asked: @escaping (AskedDialog) -> Void,
        withdrawn: @escaping (Int) -> Void
    ) throws -> DialogAnswers {
        if served != nil { throw CallError("the dialogs are served once") }
        served = Served(whose: whose, asked: asked, withdrawn: withdrawn)

        return DialogAnswers(
            answered: { [weak self] ask, value in
                guard let self else { return }
                settle(ask, kept(ask, value))
            },
            refused: { [weak self] ask in self?.settle(ask, nil) }
        )
    }

    // MARK: - Private
    // A dialog the machine hands: its reply, nil for the refusal.
    private func heard(_ page: any Page, _ dialog: PageDialog) async -> JSONValue? {
        guard let owner = asks(page) else { return nil }
        let mods = (try? await core.lastRead()) ?? []
        let mod = mods.first { mod in mod.problem == nil && mod.manifest.id == owner.mod }
        guard let name = mod?.manifest.name, let served, asks(page) != nil, !page.isGone else { return nil }
        sequence += 1
        let ask = sequence
        let from = owner.web ? dialog.origin : name

        return await withCheckedContinuation { continuation in
            let off = machine.watch(page) { [weak self] in self?.settle(ask, nil) }
            let settle = { (reply: JSONValue?) in continuation.resume(returning: reply) }
            up[ask] = Up(page: page, kind: dialog.kind, settle: settle, off: off)
            asking[ObjectIdentifier(page)] = ask
            served.asked(
                AskedDialog(
                    ask: ask,
                    page: page,
                    kind: dialog.kind,
                    message: dialog.message,
                    value: dialog.value,
                    from: from
                )
            )
        }
    }

    // Whose the page is, where it may ask: served, with no dialog up, and neither a mod's own page nor one that runs
    // no mod.
    private func asks(_ page: any Page) -> PageOwner? {
        guard let served, asking[ObjectIdentifier(page)] == nil, identity.mod(of: page) == nil,
            identity.name(of: page) == nil
        else { return nil }
        return served.whose(page)
    }

    // The reply to a dialog of its kind: a boolean for `confirm` and `leave`, a string or null for `prompt`, and
    // anything else the refusal.
    private func kept(_ ask: Int, _ value: JSONValue) -> JSONValue? {
        switch (up[ask]?.kind, value) {
        case ("confirm", .bool), ("leave", .bool), ("prompt", .string), ("prompt", .null):
            return value
        default:
            return nil
        }
    }

    // The dialog `ask` is replied `reply` and is up no more, told once.
    private func settle(_ ask: Int, _ reply: JSONValue?) {
        guard let held = up.removeValue(forKey: ask) else { return }
        asking[ObjectIdentifier(held.page)] = nil
        held.off()
        held.settle(reply)
        served?.withdrawn(ask)
    }
}
