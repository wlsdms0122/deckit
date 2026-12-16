//
//  Frames+SurfaceHolder.swift
//  DeckitShell
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import DeckitNative

extension Frames: SurfaceHolder {
    public var drawer: pid_t? { child }
}
