//
//  FrameHand.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// What a seat's hand does on a normal window's frame, by the window's id, the machine's pointer being the local seat's.
@MainActor
protocol FrameHand: AnyObject {
    func press(_ id: Int, by seat: String)
    func click(_ id: Int, _ button: Layout.Button, by seat: String)
    func move(_ id: Int, by: Point, seat: String)
    func move(_ id: Int, _ phase: Desktop.Phase, by: Point, pressed: Point?, seat: String)
    func resize(_ id: Int, edge: Layout.Edge, from: Rect?, by: Point, phase: Desktop.Phase, seat: String)
    func doubleClick(_ id: Int, by seat: String)
    func machinePointed(_ id: Int, at point: Point)
}
