//
//  MachineNotifications.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// The machine's notifications.
@MainActor
public protocol MachineNotifications: AnyObject {
    // Whether the machine took `notification`, what of it fits the machine's to show; throws where it was not shown.
    // `pressed` once the person pressed it, the app brought forward first.
    func show(_ notification: MachineNotification, pressed: @escaping @MainActor () -> Void) async throws -> Bool
}
