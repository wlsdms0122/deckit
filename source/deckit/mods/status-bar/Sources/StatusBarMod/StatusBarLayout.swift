//
//  StatusBarLayout.swift
//  StatusBarMod
//
//  Created by JSilver on 12/18/26.
//

import CoreGraphics

// The capsule laid: its size, how far its strip is scrolled and the most it scrolls, the rects of its regions, nil for
// one that holds nothing, the scrolled one's strip `extent` wide, and its items.
struct StatusBarLayout: Equatable {
    // MARK: - Property
    let width: CGFloat
    let height: CGFloat
    let scroll: CGFloat
    let most: CGFloat
    let fixed: CGRect?
    let scrolled: CGRect?
    let extent: CGFloat
    let items: [StatusBarLaidItem]

    // MARK: - Public
    // The items of `region` in the order they stand, left to right.
    func shown(in region: StatusBarRegion) -> [StatusBarLaidItem] {
        items.filter { $0.region == region }.sorted { $0.at.minX < $1.at.minX }
    }
}
