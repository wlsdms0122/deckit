//
//  FakeSeam.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import Deckit
import DeckitSystem
@testable import DeckitWeb

// The whole machine seam, which keeps what it was handed instead of reaching the machine: a person who lets every
// user sit, no transport connection that arrives, and no dialog that comes.
@MainActor
final class FakeSeam: MachineClipboard, MachineNotifications, MachineOpening, MachineApp, MachineSitting,
    MachineTransport, MachineDialogs, WebKeeping {
    // MARK: - Property
    let app = (name: "test", version: "0.0.0")
    let engines: [Engine] = []
    private(set) var opened: [String] = []
    private(set) var shown: [MachineNotification] = []
    private(set) var listened: [String] = []
    private(set) var restarts = 0
    private var text = ""
    private var kept: [String: JSONValue] = [:]

    // MARK: - Public
    func readText() -> String {
        text
    }

    func writeText(_ text: String) {
        self.text = text
    }

    func show(_ notification: MachineNotification, pressed: @escaping @MainActor () -> Void) async throws -> Bool {
        shown.append(notification)
        return true
    }

    func open(web address: String, activates: Bool) async throws {
        opened.append(address)
    }

    func open(file path: String, activates: Bool) async throws {
        opened.append(path)
    }

    func app(for address: String) -> String {
        ""
    }

    func open(app address: String) async throws {
        opened.append(address)
    }

    func restart() {
        restarts += 1
    }

    func ask(toSit user: User) async throws -> Bool {
        true
    }

    func listen(
        at path: String,
        limit: Int,
        opened: @escaping @MainActor (any TransportConnection) -> TransportListener
    ) throws -> () -> Void {
        listened.append(path)
        return {}
    }

    func dialogs(_ answer: @escaping @MainActor (any Page, PageDialog) async -> JSONValue?) {}

    func watch(_ page: any Page, ended: @escaping @MainActor () -> Void) -> @MainActor () -> Void {
        {}
    }

    func read(_ key: String) -> JSONValue? {
        kept[key]
    }

    func write(_ key: String, _ value: JSONValue) {
        kept[key] = value
    }
}
