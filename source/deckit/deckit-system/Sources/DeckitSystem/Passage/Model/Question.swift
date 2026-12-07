//
//  Question.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck

// A question main asked a page, waiting for that page's answer.
struct Question {
    // MARK: - Property
    let channel: String
    let page: ObjectIdentifier
    let answer: CheckedContinuation<JSONValue, any Error>
    let timer: Task<Void, Never>?

    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
