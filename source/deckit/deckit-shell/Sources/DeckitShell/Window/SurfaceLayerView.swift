//
//  SurfaceLayerView.swift
//  DeckitShell
//
//  Created by JSilver on 12/16/26.
//

import AppKit

// The view a SurfaceView lays: a plain layer over its bounds at its window's scale, which shows what it is given, and
// tells its size in points and its scale at each layout and each change of its backing. The machine's pointer, wheel
// and keyboard it has go to `onInput`, a first press too; a drag of files from outside the app goes to `onDrag` where
// it is over it, in its points, and nil as it leaves, and the files dropped on it to `onDrop` with where they were
// dropped. It takes the pointer only inside its `inputRegion` while it has one.
@MainActor
final class SurfaceLayerView: NSView {
    // MARK: - Property
    let surfaceLayer = CALayer()
    var onLaid: ((CGSize, CGFloat) -> Void)?
    var onInput: ((NSEvent) -> Void)?
    var onDrag: ((CGPoint?) -> Void)?
    var onDrop: (([URL], CGPoint) -> Void)?
    var inputRegion: [CGRect]? // the rects that take the pointer, from its top left; nil, all of it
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

    // Outside its input region a press, a move and a scroll go to what is under it.
    override func hitTest(_ point: NSPoint) -> NSView? {
        if let inputRegion {
            let local = convert(point, from: superview)
            guard inputRegion.contains(where: { $0.contains(local) }) else { return nil }
        }

        return super.hitTest(point)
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
        dragged(sender)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        dragged(sender)
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        onDrag?(nil)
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
    // A drag of files over the view told where it is: a copy; any other drag is no operation.
    private func dragged(_ info: NSDraggingInfo) -> NSDragOperation {
        guard !Self.files(info).isEmpty else { return [] }
        onDrag?(convert(info.draggingLocation, from: nil))
        return .copy
    }

    // The files a drag carries, by their paths.
    private static func files(_ info: NSDraggingInfo) -> [URL] {
        let urls = info.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [NSURL] ?? []
        return urls.map { $0.filePathURL ?? $0 as URL }
    }
}
