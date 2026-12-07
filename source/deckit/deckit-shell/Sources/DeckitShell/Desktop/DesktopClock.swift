//
//  DesktopClock.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// The time the desktop draws its motion by and waits on.
@MainActor
public protocol DesktopClock: AnyObject {
    // The time now, in ms.
    var now: Double { get }

    // `run` once the next frame is due.
    func later(_ run: @escaping @MainActor () -> Void)
    // `run` after `ms` ms.
    func after(_ ms: Double, _ run: @escaping @MainActor () -> Void)
}
