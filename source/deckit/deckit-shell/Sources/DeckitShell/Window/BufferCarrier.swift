//
//  BufferCarrier.swift
//  DeckitShell
//
//  Created by JSilver on 12/17/26.
//

import IOSurface
import QuartzCore

// A carrier that holds the IOSurface a process last told ready for each of its surfaces: shown as a layer's contents,
// pictured as a copy of its pixels.
@MainActor
public protocol BufferCarrier: SurfaceCarrier {
    func surface(of id: Int) -> IOSurfaceRef?
}

extension BufferCarrier {
    // MARK: - Public
    public func show(_ id: Int, on layer: CALayer) {
        layer.contents = surface(of: id)
    }

    public func picture(of id: Int, size: CGSize, scale: CGFloat) -> CGImage? {
        surface(of: id).flatMap { Self.image(of: $0) }
    }

    // MARK: - Private
    // A copy of the BGRA pixels of `surface`.
    private static func image(of surface: IOSurfaceRef) -> CGImage? {
        IOSurfaceLock(surface, .readOnly, nil)
        defer { IOSurfaceUnlock(surface, .readOnly, nil) }
        let width = IOSurfaceGetWidth(surface)
        let height = IOSurfaceGetHeight(surface)
        let stride = IOSurfaceGetBytesPerRow(surface)
        let data = Data(bytes: IOSurfaceGetBaseAddress(surface), count: stride * height)
        guard let provider = CGDataProvider(data: data as CFData),
            let space = CGColorSpace(name: CGColorSpace.sRGB)
        else { return nil }

        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: stride,
            space: space,
            bitmapInfo: CGBitmapInfo(
                rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
            ),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }
}
