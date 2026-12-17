//
//  ReadNumber.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// The number a marked part keeps as long as its view is, taken once however often the view is made again: the next
// above zero, or for a `text` part, read with no ref, the next below zero, so the parts with refs keep theirs in a row.
@MainActor
final class ReadNumber: ObservableObject {
    // MARK: - Property
    private static var last = 0
    private static var lastText = 0

    let value: Int

    // MARK: - Initializer
    init(role: String) {
        if role == SurfaceReading.text {
            Self.lastText -= 1
            value = Self.lastText
        } else {
            Self.last += 1
            value = Self.last
        }
    }
}
