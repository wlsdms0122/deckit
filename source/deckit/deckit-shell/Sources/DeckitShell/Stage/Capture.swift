//
//  Capture.swift
//  DeckitShell
//
//  Created by JSilver on 12/5/26.
//

import AppKit
import CoreImage
import Deck
import DeckitSystem

// A picture of pages as they are laid, bottom to top, made from what each page draws (StagePage.picture) and from no
// window: so the order may be one that is not shown, and a page under another is drawn whole. A page is cut to its
// clips and drawn at its opacity and scale; a material is drawn as a stand-in for the screen's, what the picture has
// under it so far blurred within its frame, rounded at its corners, at its opacity; a hidden page and a page that
// draws nothing leave nothing in the picture.
@MainActor
enum Capture {
    // How far a material blurs what is under it, in points: the radius of the blur of the material a stage lays, the
    // system's glass where it has it, its visual effect view's where not.
    static var blur: CGFloat {
        if #available(macOS 26.0, *) { return 5 }
        return 30
    }

    private static let images = CIContext(options: [.cacheIntermediates: false])

    // `rect` of the stage `laid` is on as PNG, `scale` pixels a point, clear where nothing draws.
    static func take(_ laid: [Stage.Laid], rect: CGRect, scale: CGFloat) async throws -> Data {
        var drawn: [Int: CGImage] = [:] // a layer's index -> what its page drew
        for (index, layer) in laid.enumerated() {
            guard case let .page(page, frame: frame, clips: _, input: _, opacity: opacity, scale: _) = layer,
                opacity > 0, frame.width > 0, frame.height > 0
            else { continue }
            drawn[index] = await page.picture()
        }
        return try compose(laid, drawn, rect: rect, scale: scale)
    }

    private static func compose(
        _ laid: [Stage.Laid],
        _ drawn: [Int: CGImage],
        rect: CGRect,
        scale: CGFloat
    ) throws -> Data {
        let width = Int((rect.width * scale).rounded())
        let height = Int((rect.height * scale).rounded())
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else { throw CallError("a picture is of a rect with a size", kind: "INVALID_ARGUMENT", stage: "call") }

        // Counted as the stage counts: from the rect's top left, y down.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)
        context.translateBy(x: -rect.minX, y: -rect.minY)
        for (index, layer) in laid.enumerated() {
            if case let .material(_, frame: frame, cornerRadius: cornerRadius, opacity: opacity) = layer {
                blur(context, under: frame.cg, cornerRadius: cornerRadius, opacity: opacity, of: rect, scale: scale)
                continue
            }
            guard let image = drawn[index],
                case let .page(_, frame: frame, clips: clips, input: _, opacity: opacity, scale: scaled) = layer
            else { continue }

            context.saveGState()
            if let scaled {
                context.translateBy(x: scaled.x, y: scaled.y)
                context.scaleBy(x: scaled.by, y: scaled.by)
            }
            for clip in clips {
                let radius = max(0, min(clip.cornerRadius, clip.rect.width / 2, clip.rect.height / 2))
                context.addPath(
                    CGPath(roundedRect: clip.rect.cg, cornerWidth: radius, cornerHeight: radius, transform: nil)
                )
                context.clip()
            }
            context.setAlpha(opacity)
            context.translateBy(x: frame.x, y: frame.y + frame.height)
            context.scaleBy(x: 1, y: -1)
            context.draw(image, in: CGRect(x: 0, y: 0, width: frame.width, height: frame.height))
            context.restoreGState()
        }
        guard let picture = context.makeImage(),
            let png = NSBitmapImageRep(cgImage: picture).representation(using: .png, properties: [:])
        else { throw CallError("the picture could not be made", kind: "UNAVAILABLE", stage: "call") }

        return png
    }

    // What `context`, the picture of `rect` at `scale`, has drawn so far drawn again blurred, within `laid` rounded by
    // `cornerRadius`, `opacity` of the way from what was drawn to the blur; its edges are blurred as though what is at
    // them went on past them.
    private static func blur(
        _ context: CGContext,
        under laid: CGRect,
        cornerRadius: CGFloat,
        opacity: CGFloat,
        of rect: CGRect,
        scale: CGFloat
    ) {
        guard laid.intersects(rect), let drawn = context.makeImage() else { return }
        let source = CIImage(cgImage: drawn)
        let blurred = source.clampedToExtent().applyingGaussianBlur(sigma: Double(blur * scale))
        let mixed = source.applyingFilter(
            "CIDissolveTransition",
            parameters: [kCIInputTargetImageKey: blurred, kCIInputTimeKey: opacity]
        )
        guard let image = images.createCGImage(mixed, from: source.extent) else { return }

        context.saveGState()
        let radius = max(0, min(cornerRadius, laid.width / 2, laid.height / 2))
        context.addPath(CGPath(roundedRect: laid, cornerWidth: radius, cornerHeight: radius, transform: nil))
        context.clip()
        context.setBlendMode(.copy)
        context.translateBy(x: rect.minX, y: rect.maxY)
        context.scaleBy(x: 1, y: -1)
        context.draw(image, in: CGRect(origin: .zero, size: rect.size))
        context.restoreGState()
    }
}
