//
//  RecordingStage.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import AppKit
@testable import DeckitShell

// A desktop's stage that records what it is laid, resized when a test says.
@MainActor
final class RecordingStage: DesktopStage {
    // MARK: - Property
    var size = Size(width: 1280, height: 800)
    var origin: Point?
    private(set) var laid: [Stage.Layer] = []
    private(set) var pictures: [(layers: [Stage.Layer], rect: Rect, scale: Double)] = [] // each picture asked for
    private var resized: [() -> Void] = []
    private var pressed: (Point) -> Void = { _ in }

    // MARK: - Initializer
    // MARK: - Lifecycle
    func lay(_ layers: [Stage.Layer]) {
        laid = layers
    }

    func hit(_ layers: [Stage.Layer], at point: Point) -> (page: any StagePage, at: Point)? {
        StageModel.hit(StageModel.laid(layers, webPagesIn: { _ in [] }, isClosed: \.isClosed), at: point)
    }

    // A clear PNG of the size asked.
    func capture(_ layers: [Stage.Layer], rect: Rect, scale: Double) async throws -> Data {
        pictures.append((layers, rect, scale))
        let drawn = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int((rect.width * scale).rounded()),
            pixelsHigh: Int((rect.height * scale).rounded()),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )
        return drawn?.representation(using: .png, properties: [:]) ?? Data()
    }

    func gate(_ mayTake: @escaping (NSView, NSView?) -> Bool) {}

    func whenPressed(_ listener: @escaping (Point) -> Void) {
        pressed = listener
    }

    func whenResized(_ listener: @escaping () -> Void) -> () -> Void {
        resized.append(listener)
        return {}
    }

    // MARK: - Public
    // The machine's press at `point` of the stage where no page lies.
    func press(at point: Point) {
        pressed(point)
    }

    func resize(_ size: Size) {
        self.size = size
        resized.forEach { $0() }
    }

    // MARK: - Private
}
