//
//  SurfaceTarget.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import QuartzCore

// Where a surface's frames go: sized as the app lays the surface, each render of its layer true once it is taken.
@MainActor
protocol SurfaceTarget: AnyObject {
    func size(_ id: Int, width: Double, height: Double, scale: Double) throws
    func render(_ id: Int, _ layer: CALayer) throws -> Bool
    func forget(_ id: Int)
}
