//
//  RecordingMachine.swift
//  ConformanceHost
//
//  Created by JSilver on 12/3/26.
//

import AppKit
import Foundation
import Deck
import Deckit
import DeckitSystem
import DeckitWeb
import DeckitShell

// The machine as the conformance host gives it, keeping each thing it is asked for a look and reaching none of the
// person's: it opens no address, keeping each one; shows no notification, keeping each one and pressing it when asked;
// keeps the clipboard in a file of the run's; knows the app for an address of a scheme only where the case names one;
// holds an ask to sit on the base shell and answers no on another base; hears no page's dialog; keeps what the web
// engine keeps in a file of the host app's folder; lets a request fetched through a web session reach no address but on
// the loopback address, where the runner serves the case's sites; shows no dialog of folders, the person choosing the
// folders the case names; shows no path where it lies, keeping each one; has a screen of its own, in the look the case
// names; floats each overlay window in a window of the host's off every screen, never shown nor given the keyboard; and
// holds the chords the shell asks for outside the app here, never with the machine, but one the case names unavailable
// or one held already.
@MainActor
final class RecordingMachine: MachineClipboard, MachineNotifications, MachineOpening, MachineApp, MachineSitting,
    MachineDialogs, WebKeeping, WebReaching, MachineFolders, MachineReveal, MachineScreen, MachineFloating,
    MachineKeys {
    // MARK: - Property
    // What encodeURIComponent leaves as it is.
    private static let unreserved = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()"
    )

    let app: (name: String, version: String)
    let engines: [Engine] = []
    // The screen's one display, which nothing of the person's shows.
    let areas = [Rect(x: 0, y: 0, width: 1280, height: 800)]
    var pointerArea: Rect { areas[0] }
    private(set) var dark: Bool
    // The app is in front, as the person sees its desktop.
    let inFront = true
    // The system asks for no reduced motion, as a machine without the setting.
    let reducedMotion = false
    // Each address handed to open outside the app, `{ url, activates }`, in the order handed.
    private(set) var opened: [JSONValue] = []
    // Each notification handed to show and its press, in the order handed.
    private(set) var shown: [(notification: MachineNotification, pressed: @MainActor () -> Void)] = []
    // Each path handed to show where it lies, in the order handed.
    private(set) var revealed: [String] = []
    private let clipboard: URL
    private let apps: [String: String]
    private let keptFile: URL
    private var kept: [String: JSONValue]
    private let chosen: [String]
    private var changed: [@MainActor () -> Void] = []
    private var floating: [Int: (window: HostWindow, stage: Stage)] = [:] // each overlay window's, by its id
    private let unavailable: Set<Chord.Keystroke>
    private var held: [Chord.Keystroke: (hold: Int, pressed: @MainActor () -> Void)] = [:]
    private var holds = 0
    // Each ask to sit held and not yet answered, in order, `party` the name the runner gave it, nil until then. One
    // whose party left stays held, and its answer seats nobody.
    private var asks: [(party: String?, answer: CheckedContinuation<Bool, Never>)] = []
    private let holdsAsks: Bool

    // MARK: - Initializer
    init(app: (name: String, version: String), setup: Setup) {
        self.app = app
        clipboard = URL(filePath: setup.clipboard)
        apps = setup.apps
        chosen = setup.chosen
        unavailable = Set((setup.unavailable ?? []).compactMap(Chord.keystrokeOf))
        dark = setup.appearance == "dark"
        holdsAsks = setup.base == "shell"
        keptFile = URL(filePath: setup.electron).appending(path: "web.json")
        kept = (try? Data(contentsOf: keptFile))
            .flatMap { data in try? JSONDecoder().decode([String: JSONValue].self, from: data) } ?? [:]
    }

    // MARK: - Public
    func hold(_ keystroke: Chord.Keystroke, pressed: @escaping @MainActor () -> Void) -> (@MainActor () -> Void)? {
        guard !unavailable.contains(keystroke), held[keystroke] == nil else { return nil }
        holds += 1
        let hold = holds
        held[keystroke] = (hold, pressed)
        return { [weak self] in
            if self?.held[keystroke]?.hold == hold { self?.held[keystroke] = nil }
        }
    }

    // A key pressed in another app, which reaches the chord held of its keystroke alone.
    func pressOutside(_ keystroke: Chord.Keystroke) {
        held[keystroke]?.pressed()
    }

    // The clipboard's text in the run's file, "" while there is none: it stands as the host app quits and starts.
    func readText() -> String {
        (try? String(contentsOf: clipboard, encoding: .utf8)) ?? ""
    }

    func writeText(_ text: String) {
        try? text.write(to: clipboard, atomically: true, encoding: .utf8)
    }

    func show(_ notification: MachineNotification, pressed: @escaping @MainActor () -> Void) async throws -> Bool {
        shown.append((notification, pressed))
        return true
    }

    func open(web address: String, activates: Bool) async throws {
        opened.append(.object(["url": .string(address), "activates": .bool(activates)]))
    }

    // A file kept as the file URL of its path, each segment of it percent-encoded.
    func open(file path: String, activates: Bool) async throws {
        let segments = path.split(separator: "/", omittingEmptySubsequences: false).map { segment in
            segment.addingPercentEncoding(withAllowedCharacters: Self.unreserved) ?? String(segment)
        }
        let url = "file://" + segments.joined(separator: "/")
        opened.append(.object(["url": .string(url), "activates": .bool(activates)]))
    }

    func app(for address: String) -> String {
        guard let scheme = URLComponents(string: address)?.scheme?.lowercased() else { return "" }
        return apps[scheme] ?? ""
    }

    func open(app address: String) async throws {
        opened.append(.object(["url": .string(address), "activates": .bool(true)]))
    }

    func restart() {}

    func ask(toSit user: User) async throws -> Bool {
        guard holdsAsks else { return false }
        return await withCheckedContinuation { answer in asks.append((nil, answer)) }
    }

    // The ask held last that no party names is `party`'s.
    func name(_ party: String) {
        guard let at = asks.lastIndex(where: { ask in ask.party == nil }) else { return }
        asks[at].party = party
    }

    // The ask of `party` answered, `allow` whether its user may sit: whether one of it was held.
    func answer(_ party: String, allow: Bool) -> Bool {
        guard let at = asks.firstIndex(where: { ask in ask.party == party }) else { return false }
        asks.remove(at: at).answer.resume(returning: allow)
        return true
    }

    func dialogs(_ answer: @escaping @MainActor (any Page, PageDialog) async -> JSONValue?) {}

    func watch(_ page: any Page, ended: @escaping @MainActor () -> Void) -> @MainActor () -> Void {
        {}
    }

    func reach(_ url: URL) throws {
        guard url.host() == "127.0.0.1" else { throw CallError("\(url.absoluteString) is not on the loopback address") }
    }

    func read(_ key: String) -> JSONValue? {
        kept[key]
    }

    func write(_ key: String, _ value: JSONValue) {
        kept[key] = value
        if let data = try? JSONEncoder().encode(kept) { try? data.write(to: keptFile, options: .atomic) }
    }

    // The folders the case names, the first alone where the dialog takes one, none where it names none, as a person
    // who cancels.
    func chooseFolders(title: String, button: String, message: String, multiple: Bool) async -> [String] {
        multiple ? chosen : Array(chosen.prefix(1))
    }

    func reveal(_ path: String) {
        revealed.append(path)
    }

    func appearance(_ changed: @escaping @MainActor () -> Void) {
        self.changed.append(changed)
    }

    func float(_ id: Int, at frame: Rect) -> any DesktopStage {
        let window = HostWindow(size: CGSize(width: frame.width, height: frame.height), title: "", activates: false)
        window.hide()
        let stage = Stage()
        stage.place(in: window)
        floating[id] = (window, stage)
        place(id, at: frame)

        return stage
    }

    // Its content the frame's size, the window as far off every screen as the desktop's.
    func place(_ id: Int, at frame: Rect) {
        guard let window = floating[id]?.window else { return }
        window.setContentSize(CGSize(width: frame.width, height: frame.height))
        window.frame = CGRect(origin: CGPoint(x: -40000 + frame.x, y: -38000 + frame.y), size: window.frame.size)
    }

    func focus(_ id: Int) {}

    // The window of the overlay window `id`, the view at the middle of its content given its keyboard, as a press
    // there gives it.
    func keyboard(_ id: Int) -> NSWindow? {
        guard let window = floating[id]?.window.window, let content = window.contentView else { return nil }
        content.hitTest(CGPoint(x: content.bounds.midX, y: content.bounds.midY)).map { view in
            _ = window.makeFirstResponder(view)
        }
        return window
    }

    func sink(_ id: Int) {
        guard let held = floating.removeValue(forKey: id) else { return }
        held.stage.close()
        held.window.close()
    }

    // The look turns dark, or light.
    func turn(dark: Bool) {
        guard dark != self.dark else { return }
        self.dark = dark
        changed.forEach { changed in changed() }
    }

    // MARK: - Private
}
