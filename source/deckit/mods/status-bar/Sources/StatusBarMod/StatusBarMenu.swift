//
//  StatusBarMenu.swift
//  StatusBarMod
//
//  Created by JSilver on 12/18/26.
//

import CoreGraphics

// The menu a context press opens on an item: one entry, `on` what choosing it makes of the item, and where it opens,
// in the capsule.
struct StatusBarMenu: Equatable {
    // MARK: - Property
    let id: String
    let label: String
    let isOn: Bool
    let point: CGPoint
}
