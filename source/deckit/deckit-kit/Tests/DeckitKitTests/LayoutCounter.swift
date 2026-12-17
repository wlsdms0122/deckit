//
//  LayoutCounter.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/17/26.
//

@testable import DeckitKit

// How many times a surface's host was laid out since it was counted from, each heard before the surface hears it.
@MainActor
final class LayoutCounter {
    // MARK: - Property
    var count = 0

    // MARK: - Initializer
    init(_ source: SurfaceSource) {
        guard let hosting = source.reading?.view as? SurfaceHostingView else { return }
        let heard = hosting.onChange
        hosting.onChange = { [weak self] in
            self?.count += 1
            heard?()
        }
    }
}
