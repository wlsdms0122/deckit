//
//  ChallengeResult.swift
//  DeckitSystem
//
//  Created by JSilver on 11/15/26.
//

import Foundation

// What a claimant is to sign, base64, and the schemes it may sign by.
public struct ChallengeResult: Encodable, Sendable {
    // MARK: - Property
    public let challenge: String
    public let schemes: [String]

    // MARK: - Initializer
    public init(challenge: String, schemes: [String]) {
        self.challenge = challenge
        self.schemes = schemes
    }

    // MARK: - Public
    // MARK: - Private
}
