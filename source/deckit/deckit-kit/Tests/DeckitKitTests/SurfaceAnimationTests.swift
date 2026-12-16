//
//  SurfaceAnimationTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/17/26.
//

import AppKit
import SwiftUI
import Testing
@testable import DeckitKit

// What a render of a surface's layer catches of a SwiftUI animation in a window far off every screen, never key.
@Suite("SurfaceAnimation")
@MainActor
struct SurfaceAnimationTests {
    // MARK: - Property
    private static let width = 200
    private static let height = 40

    // MARK: - Public
    // The block moves 180 points in a second, marked as animating while it does, its window's layer rendered each
    // tenth of a second as a surface's tick renders it.
    @Test("a marked part animating renders at its start, at places between and at its end, due each tick it runs")
    func rendersBetween() {
        let window = SurfaceWindow(
            contentRect: CGRect(x: -20000, y: -20000, width: Self.width, height: Self.height),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let mover = BlockMover()
        let animation = SurfaceAnimation()
        let root = MovingBlock(mover: mover, marked: true)
            .onPreferenceChange(Animating.self) { running in
                MainActor.assumeIsolated { animation.update(running) }
            }
        let hosting = SurfaceHostingView(rootView: AnyView(root))
        hosting.wantsLayer = true
        window.contentView = hosting
        window.orderFrontRegardless()
        Self.wait(0.2)
        let start = Self.place(hosting)
        let idle = animation.due()
        mover.moving = true
        withAnimation(.linear(duration: 1)) {
            mover.place = 180
        } completion: {
            mover.moving = false
        }
        var places: [Int] = []
        var due: [Bool] = []
        for _ in 0..<15 {
            Self.wait(0.1)
            places.append(Self.place(hosting) ?? -1)
            due.append(animation.due())
        }
        let between = Set(places.filter { $0 > 0 && $0 < 180 })

        #expect(start == 0)
        #expect(!idle)
        #expect(between.count >= 2, "places \(places)")
        #expect(places.last == 180, "places \(places)")
        #expect(due.prefix(5).allSatisfy { $0 }, "due \(due)")
        #expect(!animation.running && due.last == false, "due \(due)")
    }

    // MARK: - Private
    // Runs the main run loop for `seconds`.
    private static func wait(_ seconds: Double) {
        let end = Date(timeIntervalSinceNow: seconds)
        while Date() < end {
            RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.01))
        }
    }

    // The leftmost red column at the middle row of `view`'s layer rendered as a surface's tick renders it, nil where
    // none is.
    private static func place(_ view: NSView) -> Int? {
        view.layoutSubtreeIfNeeded()
        view.window?.displayIfNeeded()
        guard let layer = view.layer else { return nil }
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
        else { return nil }
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        layer.render(in: context)
        let row = height / 2
        return (0..<width).first { column in
            let at = (row * width + column) * 4
            return pixels[at] > 200 && pixels[at + 1] < 60 && pixels[at + 2] < 60
        }
    }
}
