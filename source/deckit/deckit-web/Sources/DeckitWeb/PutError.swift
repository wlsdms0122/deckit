//
//  PutError.swift
//  DeckitWeb
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// An event that cannot be put into a page, by what is wrong with it.
struct PutError: Error, CustomStringConvertible {
    // MARK: - Property
    let description: String

    // MARK: - Initializer
    init(_ description: String) {
        self.description = description
    }

    // MARK: - Public
    // MARK: - Private
}
