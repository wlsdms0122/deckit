//
//  SurfaceLayerView.swift
//  DeckitShell
//
//  Created by JSilver on 12/16/26.
//

import AppKit

// The view a SurfaceView lays: a plain layer over its bounds at its window's scale, which shows what it is given, and
// tells its size in points and its scale at each layout and each change of its backing.
@MainActor
final class SurfaceLayerView: NSView {
    // MARK: - Property
    let surfaceLayer = CALayer()
    var onLaid: ((CGSize, CGFloat) -> Void)?
    override var isFlipped: Bool { true }

    private var scale: CGFloat { window?.backingScaleFactor ?? 2 }

    // MARK: - Initializer
    init() {
        super.init(frame: .zero)
        wantsLayer = true
        surfaceLayer.anchorPoint = .zero
        surfaceLayer.contentsGravity = .resize
        layer?.addSublayer(surfaceLayer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    // MARK: - Lifecycle
    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        surfaceLayer.frame = bounds
        surfaceLayer.contentsScale = scale
        CATransaction.commit()
        onLaid?(bounds.size, scale)
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        needsLayout = true
    }

    // MARK: - Public
    // Shows `contents`, with no animation.
    func show(_ contents: Any?) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        surfaceLayer.contents = contents
        CATransaction.commit()
    }
}
