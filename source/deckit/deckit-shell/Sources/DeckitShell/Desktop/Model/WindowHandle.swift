//
//  WindowHandle.swift
//  DeckitShell
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// A handle a window shows for a seat whose pointer is in a reach of it: the seat, the name of its colour (Colours),
// the reach's edge, and the pointer from the window's top left.
public struct WindowHandle: Hashable, Sendable {
    // MARK: - Property
    public let seat: String
    public let colour: String
    public let edge: Layout.Edge
    public let point: Point
}
