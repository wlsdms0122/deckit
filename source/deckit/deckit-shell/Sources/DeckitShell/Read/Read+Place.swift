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
    func place(_ seat: String, _ ref: String) throws -> (at: Point, window: Int?) {
        guard let part = partOf(ref, for: seat), let window = Int(ref.dropFirst().prefix { $0 != "." }) else {
            throw Self.refusal("GONE", "nothing read here has that ref")
        }
        let rect = part.rect
        return (Point(x: (rect.x + rect.width / 2).rounded(), y: (rect.y + rect.height / 2).rounded()), window)
    }
}
