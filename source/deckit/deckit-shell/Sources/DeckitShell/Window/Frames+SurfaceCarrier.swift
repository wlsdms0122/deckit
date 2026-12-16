//
//  Frames+SurfaceCarrier.swift
//  DeckitShell
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import DeckitNative

extension Frames: BufferCarrier {
    public var drawer: pid_t? { child }
}
