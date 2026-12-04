//
//  SeatCursor.swift
//  DeckitShell
//
//  Created by JSilver on 12/5/26.
//

import Foundation

// A seat's cursor as the stage draws it: the seat's `id`, its user's `name`, the name of its `colour`, the point it is
// `at` and what covers it there (Marks.cursorOn), whether its name shows (Marks.nameLeft), the point the press it holds
// began at, nil while it holds no button, and whether it glides to its point (Marks.glides).
public struct SeatCursor: Hashable, Sendable {
    // MARK: - Property
    public var id: String
    public var name: String
    public var colour: String
    public var at: Point
    public var under: [Marks.Cover]?
    public var named: Bool
    public var press: Point?
    public var glide: Bool
}
