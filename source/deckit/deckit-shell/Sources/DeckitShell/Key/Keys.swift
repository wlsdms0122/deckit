//
//  Keys.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Foundation
import Deck
import Deckit
import DeckitSystem
import DeckitWire

// The keys of the app, in one table of chords, a chord one holder's at a time: one of the shell's keys, or one a mod
// took in every page of the app with deckit.app-keys, or in every app too with system.global-keys, held with the
// machine. A key pressed in a page goes to the recording of the page's mod, which takes it, then to the chord a mod
// took, which is told to that mod and taken, then to the page; one the page did not handle runs the shell's key of
// its chord. The shell's keys hold their chords before any mod's, and a mod with deckit.shell-keys sets them, kept in
// the shell's state. A chord told to a mod is input of that mod. `modOf(page)` is the mod of a page, or nil.
@MainActor
final class Keys: HostPage {
    // A chord's holder: one of the shell's keys by its id, or the page whose mod took it under `id`.
    private enum Holder {
        case shell(String)
        case mod(Taken)
    }

    private final class Taken {
        weak var page: (any Page)?
        let id: Int
        var off: (@MainActor () -> Void)?
        var drop: () -> Void = {}

        init(page: any Page, id: Int) {
            self.page = page
            self.id = id
        }
    }

    // A page recording under `id`, the keys of its mod.
    private final class Recording {
        weak var page: (any Page)?
        let id: Int
        var drop: () -> Void = {}

        init(page: any Page, id: Int) {
            self.page = page
            self.id = id
        }
    }

    // MARK: - Property
    private static let kept = "keys"

    private let desktop: Desktop
    private let machine: any MachineKeys
    private let state: KeptState
    private let modOf: (any Page) -> String?
    private var channels: LayerChannels?
    private var taken: [Chord.Keystroke: Holder] = [:]
    private var set: [String: Chord.Keystroke?] = [:] // a key's id -> the keystroke set for it, nil for none
    private var read = false
    private var recording: [String: Recording] = [:] // by mod
    // Each press told whose chord holds a modifier, until the machine's keyboard holds none of them.
    private var holding: [(keystroke: Chord.Keystroke, page: any Page, press: Int)] = []
    private var presses = 0

    // MARK: - Initializer
    init(desktop: Desktop, machine: any MachineKeys, state: KeptState, modOf: @escaping (any Page) -> String?) {
        self.desktop = desktop
        self.machine = machine
        self.state = state
        self.modOf = modOf
        for key in Chord.keys { taken[key.keystroke] = .shell(key.id) }
    }

    // MARK: - Public
    func bind(_ channels: LayerChannels) throws {
        self.channels = channels
        try channels.answer(Channels.ShellKey.take) { [weak self] payload, page in
            guard let self else { throw CallError("the shell has ended") }
            return try .bool(take(payload, by: page))
        }
        try channels.hear(Channels.ShellKey.release) { [weak self] payload, page in
            let id = payload["id"]?.finite.map(Int.init)
            for (keystroke, holder) in self?.taken ?? [:] {
                if case let .mod(one) = holder, one.page === page, one.id == id { self?.letGo(keystroke) }
            }
        }
        try channels.answer(Channels.ShellKey.list) { [weak self] _, _ in
            guard let self else { throw CallError("the shell has ended") }
            readKept()
            return .array(Chord.keys.map(entryOf))
        }
        try channels.answer(Channels.ShellKey.set) { [weak self] payload, _ in
            guard let self else { throw CallError("the shell has ended") }
            let given = payload["keystroke"] ?? .null
            guard let keystroke = given == .null ? .some(nil) : Chord.keystrokeOf(given).map(Optional.some) else {
                throw Self.invalid("keys.set takes a keystroke with a code, or none")
            }
            return try await change(payload["id"]?.string ?? "", to: keystroke)
        }
        try channels.answer(Channels.ShellKey.reset) { [weak self] payload, _ in
            guard let self else { throw CallError("the shell has ended") }
            return try await change(payload["id"]?.string ?? "", to: nil, reset: true)
        }
        try channels.hear(Channels.ShellKey.record) { [weak self] payload, page in
            self?.record(page, id: payload["id"]?.finite.map(Int.init) ?? 0)
        }
        try channels.hear(Channels.ShellKey.stopRecording) { [weak self] payload, page in
            guard let mod = self?.modOf(page), let one = self?.recording[mod], one.page === page,
                one.id == payload["id"]?.finite.map(Int.init)
            else { return }
            self?.stop(mod)
        }
    }

    // A key event of the machine's keyboard in no page: a key down goes as one pressed in the desktop's own page.
    // Each press told is let go once the keyboard holds none of its chord's modifiers; a change of the modifiers goes
    // down or up as its key's modifier is held in it or not.
    func heard(_ event: NSEvent, in page: (any HostPage)?) {
        let keystroke = Self.keystroke(of: event)
        let up = event.type == .flagsChanged ? !Chord.wentDown(keystroke) : event.type == .keyUp
        holding.removeAll { held in
            guard Chord.letGo(
                held.keystroke,
                type: up ? .up : .down,
                code: keystroke.code,
                modifiers: Set(Chord.Modifier.allCases.filter(keystroke.holds))
            ) else { return false }
            released(held.press, held.page)
            return true
        }
        guard page == nil, event.type == .keyDown else { return }
        if !handle(keystroke, in: nil) { _ = pass(keystroke) }
    }

    // A key pressed in a page of the desktop, before the page has it: whether it was taken.
    func pressed(_ event: NSEvent) -> Bool {
        guard event.type == .keyDown else { return false }
        return handle(Self.keystroke(of: event), in: Self.modOf(event, desktop))
    }

    // A key the page did not handle, for the seat `source` names, a key put for a seat, or else for the local seat:
    // Escape puts away the view that holds its keyboard, else the shell's key of its chord runs. Whether one did.
    func unhandled(_ event: NSEvent, source: String?) -> Bool {
        let keystroke = Self.keystroke(of: event)
        let seat = source ?? Desktop.local
        let plain = !(keystroke.meta || keystroke.control || keystroke.alt || keystroke.shift)
        if event.type == .keyDown, desktop.escaped(keystroke.code, plain: plain, by: seat) { return true }
        return pass(keystroke, by: seat)
    }

    func pointed(_ event: NSEvent) {}

    // MARK: - Private
    // A chord `page`'s mod takes, held with the machine too in `global`: whether it works where its scope says.
    private func take(_ payload: [JSONName: JSONValue], by page: any Page) throws -> Bool {
        let scope = payload["scope"]?.string ?? ""
        guard Chord.Scope(rawValue: scope) != nil else {
            throw Self.invalid("a chord is taken in app or global, not \(scope)")
        }
        guard let keystroke = Chord.keystrokeOf(payload["keystroke"] ?? .null) else {
            throw Self.invalid("a chord names its key by its code")
        }
        readKept()
        try refuseHeld(keystroke)
        let one = Taken(page: page, id: payload["id"]?.finite.map(Int.init) ?? 0)
        if scope == Chord.Scope.global.rawValue {
            one.off = machine.hold(keystroke) { [weak self] in self?.tell(keystroke, modified: false) }
        }
        one.drop = channels?.whenEnds(page) { [weak self] _ in self?.letGo(keystroke) } ?? {}
        taken[keystroke] = .mod(one)
        return scope != Chord.Scope.global.rawValue || one.off != nil
    }

    private func letGo(_ keystroke: Chord.Keystroke) {
        guard case let .mod(one) = taken[keystroke] else { return }
        taken[keystroke] = nil
        holding.removeAll { held in held.keystroke == keystroke }
        one.off?()
        one.drop()
    }

    private func refuseHeld(_ keystroke: Chord.Keystroke) throws {
        let by: String
        switch taken[keystroke] {
        case nil: return
        case let .shell(id): by = Chord.keys.first { key in key.id == id }?.name ?? id
        case let .mod(one): by = one.page.flatMap(modOf) ?? "a mod"
        }
        throw CallError("\(Chord.written(keystroke)) is taken by \(by)", kind: "REFUSED", stage: "call")
    }

    // `page` records under `id` the keys pressed in its mod's pages, until it stops, records again or ends.
    private func record(_ page: any Page, id: Int) {
        guard let mod = modOf(page) else { return }
        stop(mod)
        let one = Recording(page: page, id: id)
        one.drop = channels?.whenEnds(page) { [weak self, weak one] _ in
            if let one, self?.recording[mod] === one { self?.recording[mod] = nil }
        } ?? {}
        recording[mod] = one
    }

    private func stop(_ mod: String) {
        recording.removeValue(forKey: mod)?.drop()
    }

    // The recording of `mod`, then a chord a mod took: whether the key was taken.
    private func handle(_ keystroke: Chord.Keystroke, in mod: String?) -> Bool {
        if let mod, let one = recording[mod], let page = one.page {
            let recorded: JSONValue = .object(["id": .number(Double(one.id)), "keystroke": Self.value(keystroke)])
            try? channels?.tell(page, on: Channels.ShellKey.recorded, recorded)
            return true
        }
        guard case .mod = taken[keystroke] else { return false }
        tell(keystroke, modified: Chord.modified(keystroke))
        return true
    }

    // A key no page took to the shell's key of its chord, pressed by `seat`: whether one ran.
    private func pass(_ keystroke: Chord.Keystroke, by seat: String = Desktop.local) -> Bool {
        guard case let .shell(id) = taken[keystroke] else { return false }
        return desktop.pressKey(id, by: seat)
    }

    // A press of a chord a mod took told to its page, input of its mod, its release at once where `modified` is false.
    private func tell(_ keystroke: Chord.Keystroke, modified: Bool) {
        guard case let .mod(one) = taken[keystroke], let page = one.page else { return }
        desktop.input(modOf(page))
        presses += 1
        let pressed: JSONValue = .object(["id": .number(Double(one.id)), "press": .number(Double(presses))])
        try? channels?.tell(page, on: Channels.ShellKey.pressed, pressed)
        if modified {
            holding.append((keystroke, page, presses))
        } else {
            released(presses, page)
        }
    }

    private func released(_ press: Int, _ page: any Page) {
        try? channels?.tell(page, on: Channels.ShellKey.released, .object(["press": .number(Double(press))]))
    }

    // The keys set, read from the shell's state once it is read, each held in place of its default.
    private func readKept() {
        guard !read, state.isRead else { return }
        read = true
        for (id, keystroke) in Chord.keptOf(state.read(Self.kept) ?? .object([:])) {
            unhold(id)
            set[id] = keystroke
            if let keystroke, taken[keystroke] == nil { taken[keystroke] = .shell(id) }
        }
    }

    private func unhold(_ id: String) {
        guard let now = keystrokeOf(id), case let .shell(holder) = taken[now], holder == id else { return }
        taken[now] = nil
    }

    // The chord the key has now: the one set for it, or its default.
    private func keystrokeOf(_ id: String) -> Chord.Keystroke? {
        if let one = set[id] { return one }
        return Chord.keys.first { key in key.id == id }?.keystroke
    }

    private func entryOf(_ key: Chord.Key) -> JSONValue {
        var entry: [JSONName: JSONValue] = [
            "id": .string(key.id), "name": .string(key.name), "defaultKeystroke": Self.value(key.keystroke)
        ]
        if let now = keystrokeOf(key.id) { entry["keystroke"] = Self.value(now) }
        return .object(entry)
    }

    // The key `id` bound to `keystroke`, or none for nil, or to its default where `reset`, once kept.
    private func change(_ id: String, to keystroke: Chord.Keystroke?, reset: Bool = false) async throws -> JSONValue {
        guard let key = Chord.keys.first(where: { key in key.id == id }) else {
            throw Self.invalid("\(id) is none of the shell's keys")
        }
        readKept()
        let chord = reset ? key.keystroke : keystroke
        let now = keystrokeOf(id)
        if let chord, chord != now { try refuseHeld(chord) }
        var next: [JSONName: JSONValue] = [:]
        if case let .object(kept) = state.read(Self.kept) { next = kept }
        next[JSONName(id)] = reset ? nil : keystroke.map(Self.value) ?? .null
        try await state.write(Self.kept, .object(next))
        unhold(id)
        if reset { set[id] = nil } else { set.updateValue(keystroke, forKey: id) }
        if let chord { taken[chord] = .shell(id) }
        return entryOf(key)
    }

    private static func invalid(_ message: String) -> CallError {
        CallError(message, kind: "INVALID_ARGUMENT", stage: "call")
    }

    private static func value(_ keystroke: Chord.Keystroke) -> JSONValue {
        .object([
            "code": .string(keystroke.code), "meta": .bool(keystroke.meta), "control": .bool(keystroke.control),
            "alt": .bool(keystroke.alt), "shift": .bool(keystroke.shift)
        ])
    }

    private static func keystroke(of event: NSEvent) -> Chord.Keystroke {
        let flags = event.modifierFlags
        return Chord.Keystroke(
            code: KeyCode(event.keyCode).name,
            meta: flags.contains(.command),
            control: flags.contains(.control),
            alt: flags.contains(.option),
            shift: flags.contains(.shift)
        )
    }

    private static func modOf(_ event: NSEvent, _ desktop: Desktop) -> String? {
        (event.window?.firstResponder as? NSView).flatMap(desktop.modOf)
    }
}
