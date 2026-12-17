//
//  StatusBarLaidItem.swift
//  StatusBarMod
//
//  Created by JSilver on 12/18/26.
//

import CoreGraphics

// An item laid: `at` where it is drawn in its region, in the strip for one that scrolls, and `rect` the part of it in
// view, in the capsule, or nil for one scrolled out.
struct StatusBarLaidItem: Equatable {
    // MARK: - Property
    let id: String
    let region: StatusBarRegion
    let at: CGRect
    let rect: CGRect?
}
