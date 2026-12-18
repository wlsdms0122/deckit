//
//  SurfaceLayerView.swift
//  DeckitShell
//
//  Created by JSilver on 12/16/26.
//

import AppKit

// The view a SurfaceView lays: a plain layer over its bounds at its window's scale, which shows what it is given, and
// tells its size in points and its scale at each layout and each change of its backing. The machine's pointer, wheel
// and keyboard it has go to `onInput`, a first press too; the files dropped on it from outside the app go to `onDrop`
// with where they were dropped, in its points.
@MainActor
final class SurfaceLayerView: NSView {
    // MARK: - Property
    let surfaceLayer = CALayer()
    var onLaid: ((CGSize, CGFloat) -> Void)?
    var onInput: ((NSEvent) -> Void)?
    var onDrop: (([URL], CGPoint) -> Void)?
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    private var scale: CGFloat { window?.backingScaleFactor ?? 2 }

    // MARK: - Initializer
    init() {
        super.init(frame: .zero)
        wantsLayer = true
        surfaceLayer.anchorPoint = .zero
        surfaceLayer.contentsGravity = .resize
        layer?.addSublayer(surfaceLayer)
        registerForDraggedTypes([.fileURL])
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

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) { onInput?(event) }
    override func mouseUp(with event: NSEvent) { onInput?(event) }
    override func mouseDragged(with event: NSEvent) { onInput?(event) }
    override func rightMouseDown(with event: NSEvent) { onInput?(event) }
    override func rightMouseUp(with event: NSEvent) { onInput?(event) }
    override func rightMouseDragged(with event: NSEvent) { onInput?(event) }
    override func scrollWheel(with event: NSEvent) { onInput?(event) }
    override func keyDown(with event: NSEvent) { onInput?(event) }
    override func keyUp(with event: NSEvent) { onInput?(event) }
    override func flagsChanged(with event: NSEvent) { onInput?(event) }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        Self.files(sender).isEmpty ? [] : .copy
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        Self.files(sender).isEmpty ? [] : .copy
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let files = Self.files(sender)
        guard !files.isEmpty else { return false }
        onDrop?(files, convert(sender.draggingLocation, from: nil))
        return true
    }

    // MARK: - Public
    // `put` puts what is shown on the surface's layer, with no animation; `clear` takes all of it off.
    func show(_ put: (CALayer) -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        put(surfaceLayer)
        CATransaction.commit()
    }

    func clear() {
        show { layer in
            layer.contents = nil
            layer.sublayers = nil
        }
    }

    // MARK: - Private
    // The files a drag carries, by their paths.
    private static func files(_ info: NSDraggingInfo) -> [URL] {
        let urls = info.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [NSURL] ?? []
        return urls.map { $0.filePathURL ?? $0 as URL }
    }
}
