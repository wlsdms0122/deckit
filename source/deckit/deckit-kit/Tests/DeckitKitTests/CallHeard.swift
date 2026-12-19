//
//  CallHeard.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

// Whether a call was heard, marked from any task.
actor CallHeard {
    // MARK: - Property
    private(set) var isMarked = false

    // MARK: - Public
    func mark() {
        isMarked = true
    }
}
