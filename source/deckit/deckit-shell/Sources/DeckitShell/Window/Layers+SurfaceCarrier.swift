//
//  Layers+SurfaceCarrier.swift
//  DeckitShell
//
//  Created by JSilver on 12/17/26.
//

import QuartzCore
import DeckitNative

// A surface a context was told for is shown by a `CALayerHost` naming it, and has no picture: only the window server
// draws another process's context. Any other is its frames'. The host class is looked up at run time, never linked.
extension Layers: SurfaceCarrier {
    // MARK: - Public
    public var drawer: pid_t? { frames.child }

    public func show(_ id: Int, on layer: CALayer) {
        guard let context = context(of: id), let host = Self.host(context) else {
            layer.sublayers = nil
            frames.show(id, on: layer)
            return
        }
        layer.contents = nil
        host.frame = layer.bounds
        host.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        layer.sublayers = [host]
    }

    public func picture(of id: Int, size: CGSize, scale: CGFloat) -> CGImage? {
        guard context(of: id) == nil else { return nil }
        return frames.picture(of: id, size: size, scale: scale)
    }

    // MARK: - Private
    private static func host(_ context: UInt32) -> CALayer? {
        guard let type = NSClassFromString("CALayerHost") as? CALayer.Type else { return nil }
        let host = type.init()
        host.anchorPoint = .zero
        host.setValue(NSNumber(value: context), forKey: "contextId")
        return host
    }
}
