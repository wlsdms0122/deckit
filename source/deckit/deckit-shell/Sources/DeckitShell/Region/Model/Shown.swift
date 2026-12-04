//
//  Shown.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// The pages shown on screen as children's views, as last told: each is told as it comes on screen and as it leaves.
struct Shown<Key: Hashable> {
    private(set) var pages: Set<Key> = []

    // The pages now shown: answers those that came and those that left.
    mutating func show(_ now: Set<Key>) -> (opened: [Key], closed: [Key]) {
        let change = (opened: Array(now.subtracting(pages)), closed: Array(pages.subtracting(now)))
        pages = now
        return change
    }
}
