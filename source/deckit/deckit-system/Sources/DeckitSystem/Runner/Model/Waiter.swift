//
//  Waiter.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// What resumes once what the core told makes `done` true.
struct Waiter {
    // MARK: - Property
    let done: () -> Bool
    let resume: CheckedContinuation<Void, Never>

    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
