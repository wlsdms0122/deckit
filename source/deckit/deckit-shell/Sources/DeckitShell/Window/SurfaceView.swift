//
//  SurfaceView.swift
//  DeckitShell
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import IOSurface
import DeckitNative

// The content of a window whose page lays none of its own: the IOSurface its process last told ready for the surface
// `id`, held by the page's frames carrier, shown on a plain layer each time it changes. Each layout and change of
// backing tells `sized` its size in points and its scale; closed with the window, what the carrier holds for it is
// dropped.
@MainActor
public final class SurfaceView: OverlaySurface {
    // MARK: - Property
    public var view: NSView { layerView }
    public var inputRegion: [CGRect]?
    public private(set) var isClosed = false

    private let id: Int
    private let frames: Frames?
    private let layerView = SurfaceLayerView()
    private var told: CGSize?
    private var toldScale: CGFloat?

    // MARK: - Initializer
    public init(id: Int, frames: Frames?, sized: @escaping (CGSize, CGFloat) -> Void) {
        self.id = id
        self.frames = frames
        layerView.onLaid = { [weak self] size, scale in
            guard let self, !isClosed, size.width > 0, size.height > 0 else { return }
            guard size != told || scale != toldScale else { return }
            told = size
            toldScale = scale
            sized(size, scale)
        }
        frames?.watch(id) { [weak self] in self?.show() }
        show()
    }

    // MARK: - Public
    public func picture() async -> CGImage? {
        guard let surface = frames?.surface(of: id) else { return nil }
        return Self.image(of: surface)
    }

    public func close() {
        guard !isClosed else { return }
        isClosed = true
        frames?.drop(id)
        layerView.show(nil)
    }

    // MARK: - Private
    private func show() {
        guard !isClosed else { return }
        layerView.show(frames?.surface(of: id))
    }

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
