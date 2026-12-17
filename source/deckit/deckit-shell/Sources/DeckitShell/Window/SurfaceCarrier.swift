//
//  SurfaceCarrier.swift
//  DeckitShell
//
//  Created by JSilver on 12/16/26.
//

import QuartzCore

// What a page's process shows its surfaces by: what it last showed for the surface `id` put on `layer`, and pictured at
// `size` points times `scale`, nil while it showed none or the app cannot picture it. `watch` hears each time that
// changes. `drawer` is the pid of the process whose surfaces it takes, nil before one is known.
@MainActor
public protocol SurfaceCarrier: AnyObject {
    var drawer: pid_t? { get }
    func show(_ id: Int, on layer: CALayer)
    func picture(of id: Int, size: CGSize, scale: CGFloat) -> CGImage?
    func watch(_ id: Int, _ heard: @escaping () -> Void)
    func drop(_ id: Int)
}
