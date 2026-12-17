//
//  SurfaceCarrier.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import QuartzCore

// What a surface's content goes to: handed its layer once, the id of the context that shows it where the app is told
// one; sized as the app lays the surface, each render of its layer true once it is taken.
@MainActor
protocol SurfaceCarrier: AnyObject {
    func show(_ id: Int, _ layer: CALayer) -> UInt32?
    func size(_ id: Int, width: Double, height: Double, scale: Double) throws
    func render(_ id: Int, _ layer: CALayer) throws -> Bool
    func forget(_ id: Int)
}
