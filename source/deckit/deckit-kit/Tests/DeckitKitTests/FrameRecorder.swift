//
//  FrameRecorder.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/17/26.
//

import QuartzCore
@testable import DeckitKit

// A surface's target that takes each render of its layer at `width` by `height` points: how many, how many looked
// different, and the leftmost red column at the middle row of the last.
@MainActor
final class FrameRecorder: SurfaceTarget {
    // MARK: - Property
    private let width: Int
    private let height: Int
    private(set) var renders = 0
    private(set) var looks: Set<[UInt8]> = []
    private(set) var place: Int?

    // MARK: - Initializer
    init(width: Int, height: Int) {
        self.width = width
        self.height = height
    }

    // MARK: - Public
    func size(_ id: Int, width: Double, height: Double, scale: Double) throws {}

    func render(_ id: Int, _ layer: CALayer) throws -> Bool {
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: &pixels,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else { return false }
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        layer.render(in: context)
        renders += 1
        looks.insert(pixels)
        let row = height / 2
        place = (0..<width).first { column in
            let at = (row * width + column) * 4
            return pixels[at] > 200 && pixels[at + 1] < 60 && pixels[at + 2] < 60
        }

        return true
    }

    func forget(_ id: Int) {}

    // The counts start again from now.
    func reset() {
        renders = 0
        looks = []
    }
}
