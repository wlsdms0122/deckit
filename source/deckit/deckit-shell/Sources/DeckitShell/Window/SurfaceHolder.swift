//
//  SurfaceHolder.swift
//  DeckitShell
//
//  Created by JSilver on 12/16/26.
//

import IOSurface

// What holds the IOSurface a process last told ready for each of its surfaces: a page's frames carrier. `drawer` is
// the pid of the process whose surfaces it takes, nil before one is known.
@MainActor
public protocol SurfaceHolder: AnyObject {
    var drawer: pid_t? { get }
    func surface(of id: Int) -> IOSurfaceRef?
    func watch(_ id: Int, _ heard: @escaping () -> Void)
    func drop(_ id: Int)
}
