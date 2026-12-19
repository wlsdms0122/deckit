//
//  NotificationsBoard.swift
//  NotificationsMod
//
//  Created by JSilver on 12/18/26.
//

import Observation

// What the center and the toasts show, and what their presses do, which the screen sets.
@MainActor
@Observable
final class NotificationsBoard {
    // MARK: - Property
    var records: [NotificationRecord] = []
    var toasts: [NotificationRecord] = []
    var active: String?
    // Each sender's icon by its mod's id.
    var icons: [String: String] = [:]
    @ObservationIgnored var onPress: (String, Int?) -> Void = { _, _ in }
    @ObservationIgnored var onRemove: (String) -> Void = { _ in }
    @ObservationIgnored var onClear: () -> Void = {}

    // MARK: - Public
    // A row's name as it is read: its title, or its sender's name, and its body.
    nonisolated static func name(_ record: NotificationRecord) -> String {
        let title = record.title.isEmpty ? record.sender.name : record.title
        return [title, record.body].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    func choose(_ record: NotificationRecord) {
        onPress(record.id, nil)
    }

    // The active row removed, and the row that comes to its place active. Answers whether there was one.
    func removeActive() -> Bool {
        guard let removed = active else { return false }
        active = NotificationsModel.active(removing: removed, from: records.map(\.id))
        onRemove(removed)
        return true
    }
}
