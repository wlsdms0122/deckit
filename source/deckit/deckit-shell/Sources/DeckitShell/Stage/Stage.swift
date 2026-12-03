//
//  Stage.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// A page laid on a stage: its view, which the stage places and cuts, the rects of it that take the pointer, which
// the stage sets, and whether it closed.
@MainActor
public protocol StagePage: AnyObject {
    var view: NSView { get }
    // The rects that take the pointer, from its top left; nil, all of it.
    var inputRegion: [CGRect]? { get set }
    var isClosed: Bool { get }
}

// Where pages are laid in the host window: a view of its own, clear where no page draws, placed in the window's
// content, and the pages in it, drawn in the order they are laid (StageModel). Frames are from the top left, a
// stage's in the window's content and a page's in the stage.
@MainActor
public final class Stage {
    // MARK: - Property
    public typealias Layer = StageModel.Layer<any StagePage>
    public typealias Laid = StageModel.Laid<any StagePage>
    public typealias WebPages = @MainActor (any StagePage) -> [(page: any StagePage, frame: Rect)]

    public let view: NSView = StageView()
    public private(set) var size = Size(width: 0, height: 0)
    public private(set) var laid: [Laid] = []
    public private(set) weak var window: HostWindow?
    private let webPagesIn: WebPages
    private var layers: [Layer] = [] // what was asked to be laid last
    private var bounds: ((Size) -> Rect)?
    private var onClose: (() -> Void)?
    private var heard: [any NSObjectProtocol] = []
    private var resized: [Int: () -> Void] = [:]
    private var listened = 0
    private var shown: [any StagePage] = [] // the pages it put on screen, in its view or a clip of its own
    private var clips: [ObjectIdentifier: [ClipView]] = [:] // a page -> the clips it is drawn in, outermost first
    private var materials: [MaterialView] = [] // the materials laid, in the order they are, each kept for the next lay
    private var closed = false

    // MARK: - Initializer
    // `webPagesIn(page)`: the web pages a page shows, each frame in the page.
    public init(webPagesIn: @escaping WebPages = { _ in [] }) {
        self.webPagesIn = webPagesIn
    }

    // MARK: - Public
    // Into `window`'s content at `bounds` of its content's size, all of it without, fitted again as it resizes. With
    // `front` it goes over what is in the window already; without, one already there stays where it is among the
    // rest. `onClose()` is heard once it is out of a closing window.
    public func place(
        in window: HostWindow,
        bounds: ((Size) -> Rect)? = nil,
        front: Bool = false,
        onClose: (() -> Void)? = nil
    ) {
        guard !closed else { return }
        if self.window !== window {
            unhear()
            self.window = window
            let center = NotificationCenter.default
            heard = [
                center.addObserver(forName: NSWindow.didResizeNotification, object: window.window, queue: nil) {
                    [weak self] _ in MainActor.assumeIsolated { self?.fit(front: false) }
                },
                center.addObserver(forName: NSWindow.willCloseNotification, object: window.window, queue: nil) {
                    [weak self] _ in MainActor.assumeIsolated { self?.windowClosed() }
                }
            ]
        }
        self.bounds = bounds
        self.onClose = onClose
        fit(front: front)
    }

    // Heard each time the stage changes size: answers its off.
    @discardableResult
    public func whenResized(_ listener: @escaping () -> Void) -> () -> Void {
        listened += 1
        let key = listened
        resized[key] = listener

        return { [weak self] in self?.resized[key] = nil }
    }

    // Hidden, the stage and every page on it are out of sight, and take no clicks.
    public func show(_ on: Bool) {
        guard !closed else { return }
        view.isHidden = !on
    }

    // What is on the stage, bottom to top. A page hidden is kept out of the window, which a page in it would slow as
    // it resizes. A page with clips is drawn only inside each of them, cut there and never resized. A page left out,
    // or closed, is taken off, from this stage alone. A material is laid at its place in the order, and those left
    // over are taken off.
    public func lay(_ layers: [Layer]) {
        guard !closed else { return }
        self.layers = layers
        relay()
    }

    // The last layers laid again, as a page's web pages moved, came or went.
    public func relay() {
        let laid = StageModel.laid(layers, webPagesIn: webPagesIn, isClosed: \.isClosed)
        let kept = Set(laid.compactMap { layer -> ObjectIdentifier? in
            guard case let .page(page, _, _, _, _, _) = layer else { return nil }
            return ObjectIdentifier(page)
        })
        for page in shown where !kept.contains(ObjectIdentifier(page)) {
            takeOff(page)
        }
        var below: NSView?
        var shown: [any StagePage] = []
        var used = 0
        for layer in laid {
            let item: NSView
            var scaled: StageModel.Scale?
            switch layer {
            case .hidden:
                continue

            case let .page(page, frame, clips, input, opacity, scale):
                page.inputRegion = input?.map(\.cg)
                item = holder(of: page, frame: frame.cg, clips: clips)
                if item.alphaValue != opacity { item.alphaValue = opacity }
                scaled = scale
                shown.append(page)

            case let .material(material, frame, cornerRadius, opacity):
                if used == materials.count { materials.append(MaterialView()) }
                let made = materials[used]
                used += 1
                made.material = Self.effects[material] ?? .menu
                made.cornerRadius = cornerRadius
                if made.frame != frame.cg { made.frame = frame.cg }
                if made.alphaValue != opacity { made.alphaValue = opacity }
                item = made
            }
            if item.superview !== view {
                view.addSubview(item, positioned: .above, relativeTo: below)
            } else if let index = view.subviews.firstIndex(of: item),
                index != (below.flatMap { view.subviews.firstIndex(of: $0) }.map { $0 + 1 } ?? 0)
            {
                view.addSubview(item, positioned: .above, relativeTo: below)
            }
            draw(item, scaled: scaled)
            below = item
        }
        materials[used...].forEach { $0.removeFromSuperview() }
        materials.removeSubrange(used...)
        self.shown = shown
        self.laid = laid
    }

    // Whether `page` is on the stage, laid and not hidden.
    public func shows(_ page: any StagePage) -> Bool {
        shown.contains { $0 === page }
    }

    // The page a press at `point` of the stage reaches were `layers` what is laid, read from the list and from no
    // view, and the point from that page's top left.
    public func hit(_ layers: [Layer], at point: Point) -> (page: any StagePage, at: Point)? {
        StageModel.hit(StageModel.laid(layers, webPagesIn: webPagesIn, isClosed: \.isClosed), at: point)
    }

    // The stage ended: its pages taken off and it out of its window.
    public func close() {
        guard !closed else { return }
        lay([])
        unhear()
        window = nil
        view.removeFromSuperview()
        closed = true
    }

    // MARK: - Private
    private static let effects: [StageModel.Material: NSVisualEffectView.Material] = [
        .hud: .hudWindow,
        .window: .underWindowBackground,
        .sidebar: .sidebar,
        .menu: .menu,
        .popover: .popover
    ]

    private func fit(front: Bool) {
        guard let window, let content = window.window.contentView else { return }
        let whole = Size(width: content.bounds.width, height: content.bounds.height)
        let frame = bounds?(whole) ?? Rect(x: 0, y: 0, size: whole)
        if view.superview !== content || front {
            view.removeFromSuperview()
            content.addSubview(view)
        }
        view.frame = CGRect(
            x: frame.x,
            y: content.isFlipped ? frame.y : content.bounds.height - frame.y - frame.height,
            width: frame.width,
            height: frame.height
        )
        guard frame.size != size else { return }
        size = frame.size
        resized.values.forEach { $0() }
    }

    private func windowClosed() {
        unhear()
        window = nil
        lay([])
        view.removeFromSuperview()
        onClose?()
    }

    private func unhear() {
        heard.forEach { NotificationCenter.default.removeObserver($0) }
        heard = []
    }

    // The view laid on the stage for `page`: the page's own at its frame, or the outermost of the clips it is drawn in,
    // each inside the one before it.
    private func holder(of page: any StagePage, frame: CGRect, clips shapes: [StageModel.Clip]) -> NSView {
        let key = ObjectIdentifier(page)
        guard !shapes.isEmpty else {
            dropClips(of: page)
            if page.view.frame != frame { page.view.frame = frame }
            return page.view
        }
        if clips[key]?.count != shapes.count {
            dropClips(of: page)
            let made = shapes.map { _ in ClipView() }
            zip(made, made.dropFirst()).forEach { $0.addSubview($1) }
            clips[key] = made
        }
        let cuts = clips[key] ?? []
        if page.view.alphaValue != 1 { page.view.alphaValue = 1 }
        draw(page.view, scaled: nil)
        var origin = CGPoint.zero
        for (cut, shape) in zip(cuts, shapes) {
            let inside = shape.rect.cg.offsetBy(dx: -origin.x, dy: -origin.y)
            if cut.frame != inside { cut.frame = inside }
            cut.cornerRadius = shape.cornerRadius
            origin = shape.rect.cg.origin
        }
        if let last = cuts.last, page.view.superview !== last { last.addSubview(page.view) }
        let inside = frame.offsetBy(dx: -origin.x, dy: -origin.y)
        if page.view.frame != inside { page.view.frame = inside }
        return cuts[0]
    }

    // `item`, laid on the stage, drawn as `scale` has it by its layer's transform, its frame left as laid, so what is
    // in it is laid once at its own size and drawn scaled; drawn as laid without one. The transform is worked out from
    // the layer's place in its superlayer, whichever way that counts y and wherever its anchor is.
    private func draw(_ item: NSView, scaled scale: StageModel.Scale?) {
        guard let scale else {
            if let layer = item.layer, !CATransform3DIsIdentity(layer.transform) {
                layer.transform = CATransform3DIdentity
            }
            return
        }
        if item.layer == nil { item.wantsLayer = true }
        guard let layer = item.layer else { return }
        let laid = item.frame
        let drawn = CGRect(
            x: laid.minX * scale.by + scale.x,
            y: laid.minY * scale.by + scale.y,
            width: laid.width * scale.by,
            height: laid.height * scale.by
        )
        let at = layer.position
        let from = CGPoint(
            x: at.x - layer.anchorPoint.x * layer.bounds.width,
            y: at.y - layer.anchorPoint.y * layer.bounds.height
        )
        // Whether the superlayer counts y down, as the stage does: told by where it has the layer, or by its flag where
        // the layer stands as far from its top as from its bottom.
        let height = layer.superlayer?.bounds.height ?? view.bounds.height
        let down = abs(laid.minY - (height - laid.maxY)) > 0.5
            ? abs(from.y - laid.minY) <= 0.5
            : layer.superlayer?.isGeometryFlipped ?? true
        let to = down ? drawn.origin : CGPoint(x: drawn.minX, y: height - drawn.maxY)
        let moved = CATransform3DMakeTranslation(
            to.x - at.x - scale.by * (from.x - at.x),
            to.y - at.y - scale.by * (from.y - at.y),
            0
        )
        let transform = CATransform3DScale(moved, scale.by, scale.by, 1)
        if !CATransform3DEqualToTransform(layer.transform, transform) { layer.transform = transform }
    }

    private func takeOff(_ page: any StagePage) {
        page.inputRegion = nil
        if !dropClips(of: page), page.view.superview === view { page.view.removeFromSuperview() }
    }

    // The clips `page` is drawn in taken off, the page out of them. Answers whether it had any.
    @discardableResult
    private func dropClips(of page: any StagePage) -> Bool {
        guard let cuts = clips.removeValue(forKey: ObjectIdentifier(page)) else { return false }
        if page.view.superview === cuts.last { page.view.removeFromSuperview() }
        cuts.first?.removeFromSuperview()
        return true
    }
}

extension Rect {
    var cg: CGRect { CGRect(x: x, y: y, width: width, height: height) }
}

// A stage's view: flipped, so its pages' frames are from its top left.
private final class StageView: NSView {
    override var isFlipped: Bool { true }
}

// A material laid on the stage, rounded at its corners and taking no clicks: the system's glass, `.regular`, where it
// has it, which shows what the window shows under it, or in a clear window what is behind the window; elsewhere the
// visual effect view of its `material`, blurring the same.
private final class MaterialView: NSView {
    var material: NSVisualEffectView.Material = .menu {
        didSet { (effect as? NSVisualEffectView)?.material = material }
    }

    var cornerRadius: CGFloat = 0 {
        didSet {
            layer?.cornerRadius = cornerRadius
            if #available(macOS 26.0, *) { (effect as? NSGlassEffectView)?.cornerRadius = cornerRadius }
        }
    }

    private let effect: NSView

    override init(frame: CGRect) {
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.style = .regular
            effect = glass
        } else {
            effect = EffectView()
        }
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        effect.frame = bounds
        effect.autoresizingMask = [.width, .height]
        addSubview(effect)
    }

    required init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

// A visual effect view that blends within its window, so it blurs what the window shows under it; in a clear window,
// which shows nothing under it, it blurs what is behind the window.
private final class EffectView: NSVisualEffectView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        blendingMode = window?.isOpaque == false ? .behindWindow : .withinWindow
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        blendingMode = .withinWindow
        state = .active
    }

    required init?(coder: NSCoder) { nil }
}

// What a page is cut to: flipped like the stage, drawing nothing, and taking no clicks where its page is not, nor
// outside its rounded corners.
private final class ClipView: NSView {
    override var isFlipped: Bool { true }

    var cornerRadius: CGFloat = 0 {
        didSet { layer?.cornerRadius = cornerRadius }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        clipsToBounds = true
    }

    required init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let inside = convert(point, from: superview)
        if cornerRadius > 0,
            !NSBezierPath(roundedRect: bounds, xRadius: cornerRadius, yRadius: cornerRadius).contains(inside)
        {
            return nil
        }
        let hit = super.hitTest(point)
        return hit === self ? nil : hit
    }
}
