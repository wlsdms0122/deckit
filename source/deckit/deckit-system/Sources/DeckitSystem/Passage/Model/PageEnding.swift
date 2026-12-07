//
//  PageEnding.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// How a page's document ended.
public enum PageEnding: Equatable, Sendable {
    // Another document of the page took its place: a reload or a navigation that committed.
    case replaced
    // Its process ended, as `why` says.
    case gone(String)
    // It did not load, as `why` says; no document of it ran.
    case failed(String)
    // The page closed.
    case destroyed

    // MARK: - Property
    // Whether a document of the page ran and ended: one that did not load ran none.
    public var endsDocument: Bool {
        guard case .failed = self else { return true }
        return false
    }

    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
