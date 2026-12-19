//
//  StatusBarDrawnItem.swift
//  StatusBarMod
//
//  Created by JSilver on 12/18/26.
//

import CoreGraphics

// Where an item's button is drawn in the capsule, `at`, and the part of it its region shows, `shown`, both in the
// capsule's space.
struct StatusBarDrawnItem: Equatable {
    // MARK: - Property
    let at: CGRect
    let shown: CGRect
}
