//
//  TokenMotion.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// A role's motion of the token: a spring of damping 1 that answers in `response` seconds, and `fade`, the seconds it
// takes to settle, for what fades or changes colour.
public struct TokenMotion: Equatable, Sendable {
    // MARK: - Property
    public let response: Double
    public let fade: Double

    public var animation: Animation {
        .spring(response: response, dampingFraction: 1)
    }

    // MARK: - Initializer
    public init(response: Double, fade: Double) {
        self.response = response
        self.fade = fade
    }
}
