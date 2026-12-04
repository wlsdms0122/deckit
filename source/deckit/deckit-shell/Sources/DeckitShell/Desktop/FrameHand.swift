//
//  FrameHand.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// What the person's hand does on a normal window's frame, by the window's id.
@MainActor
protocol FrameHand: AnyObject {
    func press(_ id: Int)
    func click(_ id: Int, _ button: Layout.Button)
    func move(_ id: Int, by: Point)
    func resize(_ id: Int, edge: Layout.Edge, by: Point)
    func doubleClick(_ id: Int)
}
