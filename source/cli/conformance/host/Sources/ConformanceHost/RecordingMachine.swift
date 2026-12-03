//
//  RecordingMachine.swift
//  ConformanceHost
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import Deckit
import DeckitSystem
import DeckitWeb

// The machine as the conformance host gives it, keeping each thing it is asked for a look and reaching none of the
// person's: it opens no address, keeping each one; shows no notification, keeping each one and pressing it when asked;
// keeps the clipboard in a file of the run's; knows the app for an address of a scheme only where the case names one;
// takes no ask to sit; hears no page's dialog; keeps what the web engine keeps in a file of the host app's folder; and
// lets a request fetched through a web session reach no address but on the loopback address, where the runner serves
// the case's sites.
@MainActor
final class RecordingMachine: MachineClipboard, MachineNotifications, MachineOpening, MachineApp, MachineSitting,
    MachineDialogs, WebKeeping, WebReaching {
    // MARK: - Property
    // What encodeURIComponent leaves as it is.
    private static let unreserved = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()"
    )

    let app: (name: String, version: String)
    let engines: [Engine] = []
    // Each address handed to open outside the app, `{ url, activates }`, in the order handed.
    private(set) var opened: [JSONValue] = []
    // Each notification handed to show and its press, in the order handed.
    private(set) var shown: [(notification: MachineNotification, pressed: @MainActor () -> Void)] = []
    private let clipboard: URL
    private let apps: [String: String]
    private let keptFile: URL
    private var kept: [String: JSONValue]

    // MARK: - Initializer
    init(app: (name: String, version: String), setup: Setup) {
        self.app = app
        clipboard = URL(filePath: setup.clipboard)
        apps = setup.apps
        keptFile = URL(filePath: setup.electron).appending(path: "web.json")
        kept = (try? Data(contentsOf: keptFile))
            .flatMap { data in try? JSONDecoder().decode([String: JSONValue].self, from: data) } ?? [:]
    }

    // MARK: - Public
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
        false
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

    // MARK: - Private
}
