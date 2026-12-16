//
//  SittingAlert.swift
//  DeckitApp
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import Deckit
import DeckitSystem

// Each ask to sit as an alert on the host window, Deny and Allow, Deny its cancel; put away when the ask is
// cancelled.
@MainActor
final class SittingAlert: MachineSitting {
    // MARK: - Property
    private let host: @MainActor () -> NSWindow?
    // The alerts shown, by the ask's id.
    private var shown: [UUID: NSAlert] = [:]

    // MARK: - Initializer
    init(host: @escaping @MainActor () -> NSWindow?) {
        self.host = host
    }

    // MARK: - Public
    // Allow answers yes; Deny, the alert put away, or no host window, no.
    func ask(toSit user: User) async throws -> Bool {
        guard let window = host() else { return false }
        let id = UUID()
        let alert = NSAlert()
        alert.messageText = "\(user.name) asks to sit"
        alert.addButton(withTitle: "Deny").keyEquivalent = "\u{1b}"
        alert.addButton(withTitle: "Allow")
        let response = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                shown[id] = alert
                alert.beginSheetModal(for: window) { response in continuation.resume(returning: response) }
            }
        } onCancel: {
            Task { @MainActor in self.putAway(id) }
        }
        shown[id] = nil

        return response == .alertSecondButtonReturn && !Task.isCancelled
    }

    // MARK: - Private
    private func putAway(_ id: UUID) {
        guard let alert = shown.removeValue(forKey: id), let window = alert.window.sheetParent else { return }
        window.endSheet(alert.window, returnCode: .alertFirstButtonReturn)
    }
}
