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
    // it once it is scrolled into view, and `window`, the window it is of.
    func place(_ seat: String, _ ref: String) async throws -> (at: Point, window: Int?) {
        let (rect, window) = try await placeOf(seat, ref, scrolls: true)
        return (Self.middleOf(rect), window)
    }

    // Where what `ref` names is on the desktop, what shows of an element in its page, and the window it is of; with
    // `scrolls`, once an element is scrolled into view. Refused GONE for a ref that names nothing.
    func placeOf(_ seat: String, _ ref: String, scrolls: Bool) async throws -> (rect: Rect, window: Int?) {
        if let part = partOf(ref, for: seat), let window = Int(ref.dropFirst().prefix { $0 != "." }) {
            return (part.rect, window)
        }
        let (page, named, window, fact) = try pageOf(ref)
        let shown = scrolls ? try await pages.place(page, named) : try await pages.node(page, named)["rect"]
        guard let inPage = Self.rectOf(shown) else { throw Self.refusal("GONE", "nothing read here has that ref") }
        let on = fact.rect
        let (left, top) = (max(0, inPage.x), max(0, inPage.y))
        let width = max(1, min(on.width, inPage.x + inPage.width) - left)
        let height = max(1, min(on.height, inPage.y + inPage.height) - top)
        return (Rect(x: on.x + left, y: on.y + top, width: width, height: height), window)
    }

    private static func middleOf(_ rect: Rect) -> Point {
        Point(x: (rect.x + rect.width / 2).rounded(), y: (rect.y + rect.height / 2).rounded())
    }
}
