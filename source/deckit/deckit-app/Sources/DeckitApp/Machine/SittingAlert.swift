//
//  SittingAlert.swift
//  DeckitApp
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import Deckit
import DeckitSystem

// Each ask to sit as an alert of the app's own, on no window, Deny and Allow, Deny its cancel; put away when the ask
// is cancelled.
@MainActor
final class SittingAlert: MachineSitting {
    // MARK: - Property
    // The alerts shown, by the ask's id.
    private var shown: [UUID: NSAlert] = [:]

    // MARK: - Initializer
    // MARK: - Public
    // Allow answers yes; Deny or the alert put away, no.
    func ask(toSit user: User) async throws -> Bool {
        let id = UUID()
        let alert = NSAlert()
        alert.messageText = "\(user.name) asks to sit"
        alert.addButton(withTitle: "Deny").keyEquivalent = "\u{1b}"
        alert.addButton(withTitle: "Allow")
        let response = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                shown[id] = alert
                // The modal run starts after the ask has returned to its caller's turn.
                DispatchQueue.main.async { continuation.resume(returning: alert.runModal()) }
            }
        } onCancel: {
            Task { @MainActor in self.putAway(id) }
        }
        shown[id] = nil

        return response == .alertSecondButtonReturn && !Task.isCancelled
    }

    // MARK: - Private
    // An alert under another's modal run stays until it is answered; its answer is then no.
    private func putAway(_ id: UUID) {
        guard let alert = shown.removeValue(forKey: id), NSApp.modalWindow === alert.window else { return }
        NSApp.abortModal()
    }
}
