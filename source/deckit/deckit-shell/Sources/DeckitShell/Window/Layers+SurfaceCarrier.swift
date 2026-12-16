//
//  Layers+SurfaceCarrier.swift
//  DeckitShell
//
//  Created by JSilver on 12/17/26.
//

import Metal
import QuartzCore
import DeckitNative

// A surface a context was told for is shown by a `CALayerHost` naming it, and pictured by rendering a fresh one in
// process with `CARenderer`; any other is its frames'. The host class is looked up at run time, never linked.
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
        guard let context = context(of: id) else { return frames.picture(of: id, size: size, scale: scale) }
        return Self.render(context, size: size, scale: scale)
    }

    // MARK: - Private
    private static func host(_ context: UInt32) -> CALayer? {
        guard let type = NSClassFromString("CALayerHost") as? CALayer.Type else { return nil }
        let host = type.init()
        host.anchorPoint = .zero
        host.setValue(NSNumber(value: context), forKey: "contextId")
        return host
    }

    // The context `context` rendered at `size` points times `scale` over a clear layer, as BGRA pixels.
    private static func render(_ context: UInt32, size: CGSize, scale: CGFloat) -> CGImage? {
        let width = Int(size.width * scale)
        let height = Int(size.height * scale)
        guard width > 0, height > 0, let host = host(context), let device = MTLCreateSystemDefaultDevice(),
            let queue = device.makeCommandQueue()
        else { return nil }
        let described = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm,
            width: width,
            height: height,
            mipmapped: false
        )
        described.usage = [.renderTarget, .shaderRead]
        described.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: described) else { return nil }
        let root = CALayer()
        root.frame = CGRect(x: 0, y: 0, width: width, height: height)
        host.bounds = CGRect(origin: .zero, size: size)
        host.position = .zero
        host.transform = CATransform3DMakeScale(scale, scale, 1)
        root.addSublayer(host)
        let renderer = CARenderer(mtlTexture: texture, options: [kCARendererMetalCommandQueue: queue])
        renderer.layer = root
        renderer.bounds = root.bounds
        CATransaction.flush()
        renderer.beginFrame(atTime: CACurrentMediaTime(), timeStamp: nil)
        renderer.addUpdate(renderer.bounds)
        renderer.render()
        renderer.endFrame()
        guard let done = queue.makeCommandBuffer() else { return nil }
        done.commit()
        done.waitUntilCompleted()
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        texture.getBytes(
            &bytes,
            bytesPerRow: width * 4,
            from: MTLRegionMake2D(0, 0, width, height),
            mipmapLevel: 0
        )
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return bytes.withUnsafeMutableBytes { pixels in
            CGContext(
                data: pixels.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
            )?.makeImage()
        }
    }
}
