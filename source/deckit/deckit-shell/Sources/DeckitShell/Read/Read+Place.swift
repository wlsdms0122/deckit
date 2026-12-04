//
//  Read+Place.swift
//  DeckitShell
//
//  Created by JSilver on 12/5/26.
//

import Foundation
import Deck
import DeckitSystem

// Where a seat's pointer goes for a ref a reading named.
extension Read {
    // Where the pointer of `seat` goes for what `ref` names: `at`, the desktop's point at the middle of what shows of
    // it, and `window`, the window it is of. Refused GONE for a ref that names nothing.
    // An element of a document is scrolled into view first, and what shows of it in its page is where it goes.
    func place(_ seat: String, _ ref: String) async throws -> (at: Point, window: Int?) {
        if let part = partOf(ref, for: seat), let window = Int(ref.dropFirst().prefix { $0 != "." }) {
            return (Self.middleOf(part.rect), window)
        }
        let (page, named, window, fact) = try pageOf(ref)
        guard let inPage = Self.rectOf(try await pages.place(page, named)) else {
            throw Self.refusal("GONE", "nothing read here has that ref")
        }
        let on = fact.rect
        let (left, top) = (max(0, inPage.x), max(0, inPage.y))
        let width = max(1, min(on.width, inPage.x + inPage.width) - left)
        let height = max(1, min(on.height, inPage.y + inPage.height) - top)
        return (Self.middleOf(Rect(x: on.x + left, y: on.y + top, width: width, height: height)), window)
    }

    private static func middleOf(_ rect: Rect) -> Point {
        Point(x: (rect.x + rect.width / 2).rounded(), y: (rect.y + rect.height / 2).rounded())
    }
}
