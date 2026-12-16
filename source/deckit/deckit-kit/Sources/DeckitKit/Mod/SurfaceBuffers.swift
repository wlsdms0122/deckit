//
//  SurfaceBuffers.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import IOSurface

// The two buffers of a surface's generation, at its size in pixels, the index of the one sent last and of each sent.
struct SurfaceBuffers {
    let generation: UInt64
    let width: Int
    let height: Int
    let scale: Double
    let buffers: [IOSurfaceRef]
    var sent: Int?
    var readied: Set<Int> = []
}
