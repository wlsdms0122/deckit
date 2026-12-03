//
//  RecordingMachine.swift
//  DeckitNativeTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import DeckitSystem

// The machine as a test stands it in: it keeps what it is asked, in `asked`, each a line, and touches nothing of the
// real machine. A notification is pressed by the test (`press`).
@MainActor
final class RecordingMachine: MachineClipboard, MachineNotifications, MachineOpening {
    // MARK: - Property
    private(set) var asked: [String] = []
    private var copied = ""
    private var presses: [@MainActor () -> Void] = []

    // MARK: - Initializer
    init() {}

    // MARK: - Lifecycle
    func readText() -> String {
        asked.append("read")
        return copied
    }

    func writeText(_ text: String) {
        asked.append("write \(text)")
        copied = text
    }

    func show(_ notification: MachineNotification, pressed: @escaping @MainActor () -> Void) async throws -> Bool {
        asked.append("show \(notification.title) \(notification.body) \(notification.silent)")
        presses.append(pressed)
        return true
    }

    func open(web address: String, activates: Bool) async throws {
        asked.append("web \(address) \(activates)")
    }

    func open(file path: String, activates: Bool) async throws {
        asked.append("file \(path) \(activates)")
    }

    func app(for address: String) -> String {
        ""
    }

    func open(app address: String) async throws {
        asked.append("app \(address)")
    }

    // MARK: - Public
    // The person presses the notification shown `index`th.
    func press(_ index: Int) {
        presses[index]()
    }

    // MARK: - Private
}
