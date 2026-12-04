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
    private(set) var laid: [Stage.Layer] = []
    private var resized: [() -> Void] = []

    // MARK: - Initializer
    // MARK: - Lifecycle
    func lay(_ layers: [Stage.Layer]) {
        laid = layers
    }

    func hit(_ layers: [Stage.Layer], at point: Point) -> (page: any StagePage, at: Point)? {
        StageModel.hit(StageModel.laid(layers, webPagesIn: { _ in [] }, isClosed: \.isClosed), at: point)
    }

    func gate(_ mayTake: @escaping (NSView, NSView?) -> Bool) {}

    func whenResized(_ listener: @escaping () -> Void) -> () -> Void {
        resized.append(listener)
        return {}
    }

    // MARK: - Public
    func resize(_ size: Size) {
        self.size = size
        resized.forEach { $0() }
    }

    // MARK: - Private
}
