//
//  SurfaceHolder.swift
//  DeckitShell
//
//  Created by JSilver on 12/16/26.
//

import IOSurface

// What holds the IOSurface a process last told ready for each of its surfaces: a page's frames carrier.
@MainActor
public protocol SurfaceHolder: AnyObject {
    func surface(of id: Int) -> IOSurfaceRef?
    func watch(_ id: Int, _ heard: @escaping () -> Void)
    func drop(_ id: Int)
}
