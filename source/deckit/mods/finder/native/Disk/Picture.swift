//
//  Picture.swift
//  Disk
//
//  Created by JSilver on 12/14/26.
//

import AppKit

// Pictures as PNG data URLs, the form the Finder's page shows.
enum Picture {
    // `image` drawn `points` on a side at scale 2.
    @MainActor
    static func icon(_ image: NSImage, points: CGFloat) -> String? {
        let pixels = Int(points * 2)
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixels,
            pixelsHigh: pixels,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return nil }
        bitmap.size = NSSize(width: points, height: points)
        guard let graphics = NSGraphicsContext(bitmapImageRep: bitmap) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphics
        image.draw(in: NSRect(x: 0, y: 0, width: points, height: points))
        NSGraphicsContext.restoreGraphicsState()
        return dataURL(bitmap)
    }

    static func image(_ image: CGImage) -> String? {
        dataURL(NSBitmapImageRep(cgImage: image))
    }

    private static func dataURL(_ bitmap: NSBitmapImageRep) -> String? {
        guard let png = bitmap.representation(using: .png, properties: [:]) else { return nil }
        return "data:image/png;base64," + png.base64EncodedString()
    }
}
