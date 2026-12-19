//
//  NotificationsDrawer.swift
//  NotificationsMod
//
//  Created by JSilver on 12/18/26.
//

// What draws the toasts while a screen stands: it shows one, hides one, and tells whether the app is in front.
@MainActor
struct NotificationsDrawer {
    // MARK: - Property
    let show: (NotificationRecord) -> Void
    let hide: (String) -> Void
    let active: () async -> Bool
}
