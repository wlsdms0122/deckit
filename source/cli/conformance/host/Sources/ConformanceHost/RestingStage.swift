//
//  RestingStage.swift
//  ConformanceHost
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import DeckitShell
import Foundation

// The desktop's stage, which tells when what the desktop lays there rests: a window drawn scaled or moving is laid
// anew a frame at a time.
@MainActor
final class RestingStage: DesktopStage {
    // MARK: - Property
    // How long nothing is laid anew before the stage rests, and how long the hand waits for it at most.
    private static let rests = Duration.milliseconds(50)
    private static let waits = Duration.seconds(2)

    var size: Size { stage.size }
    var origin: Point? { stage.origin }

    private let stage: Stage
    private(set) var pages: [(page: any StagePage, rect: Rect)] = [] // each page laid last, back to front
    private var laid: [Drawn] = [] // each layer laid last

    // MARK: - Initializer
    init(_ stage: Stage) {
        self.stage = stage
    }

    // MARK: - Public
    // Each page laid is seen, its animation frames running.
    func lay(_ layers: [Stage.Layer]) {
        pages = layers.compactMap { layer in
            guard case let .page(page, rect, _, _, _, _) = layer else { return nil }
            return (page, rect)
        }
        laid = layers.compactMap { layer in
            switch layer {
            case let .page(page, rect, _, _, _, scale):
                Host.seen(page.view)
                return Drawn(rect: rect, scale: scale)
            case let .material(_, rect, _, _): return Drawn(rect: rect, scale: nil)
            case .hidden: return nil
            }
        }
        stage.lay(layers)
    }

    func hit(_ layers: [Stage.Layer], at point: Point) -> (page: any StagePage, at: Point)? {
        stage.hit(layers, at: point)
    }

    func capture(_ layers: [Stage.Layer], rect: Rect, scale: Double) async throws -> Data {
        try await stage.capture(layers, rect: rect, scale: scale)
    }

    func gate(_ mayTake: @escaping (NSView, NSView?) -> Bool) {
        stage.gate(mayTake)
    }

    func whenPressed(_ listener: @escaping (Point) -> Void) {
        stage.whenPressed(listener)
    }

    @discardableResult
    func whenResized(_ listener: @escaping () -> Void) -> () -> Void {
        stage.whenResized(listener)
    }

    // Once nothing drawn scaled is laid and nothing was laid anew for `rests`, within `waits`.
    func atRest() async {
        var seen: [Drawn]?
        var waited = Duration.zero
        while waited < Self.waits {
            if laid == seen, !laid.contains(where: { $0.scale != nil }) { return }
            seen = laid
            try? await Task.sleep(for: Self.rests)
            waited += Self.rests
        }
    }
}

extension RestingStage {
    // A layer as laid: its frame and the scale it is drawn at.
    private struct Drawn: Equatable {
        let rect: Rect
        let scale: StageModel.Scale?
    }
}
