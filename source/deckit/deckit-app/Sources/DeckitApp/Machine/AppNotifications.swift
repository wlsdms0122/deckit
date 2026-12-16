//
//  AppNotifications.swift
//  DeckitApp
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import UserNotifications
import DeckitSystem

// Notifications shown as the machine shows an app's. Permission is asked when the first is shown.
@MainActor
final class AppNotifications: NSObject, MachineNotifications, UNUserNotificationCenterDelegate {
    // MARK: - Property
    // What hears each notification shown pressed, by its id.
    private var pressing: [String: @MainActor () -> Void] = [:]

    // MARK: - Public
    // False where the app has no bundle to show them as or the person did not allow them.
    func show(_ notification: MachineNotification, pressed: @escaping @MainActor () -> Void) async throws -> Bool {
        guard Bundle.main.bundleIdentifier != nil else { return false }
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        guard try await center.requestAuthorization(options: [.alert, .sound]) else { return false }
        let content = UNMutableNotificationContent()
        content.title = notification.title
        content.body = notification.body
        content.sound = notification.silent ? nil : .default
        let id = UUID().uuidString
        pressing[id] = pressed
        do {
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
        } catch {
            pressing[id] = nil
            throw error
        }

        return true
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let id = response.notification.request.identifier
        completionHandler()
        Task { @MainActor in self.pressed(id) }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    // MARK: - Private
    private func pressed(_ id: String) {
        guard let pressed = pressing.removeValue(forKey: id) else { return }
        NSApp.activate(ignoringOtherApps: true)
        pressed()
    }
}
