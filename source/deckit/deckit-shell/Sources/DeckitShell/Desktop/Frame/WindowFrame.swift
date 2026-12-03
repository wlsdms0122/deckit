//
//  WindowFrame.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// What the person's hand does on a normal window's frame, by the window's id.
@MainActor
protocol FrameHand: AnyObject {
    func press(_ id: Int)
    func click(_ id: Int, _ button: Layout.Button)
    func move(_ id: Int, by: Point)
    func resize(_ id: Int, edge: Layout.Edge, by: Point)
    func doubleClick(_ id: Int)
}

// A normal window's frame, laid on the stage under its content at its surface (Layout.partsOf): the window's rounded
// body over its shadow, and the title bar of a titled one with its title, dimmed while the window is not key. A press
// on an edge's reach drags that edge, one on the title bar drags the window or, twice, double clicks it, and one on
// the body presses the window, each told to `hand` as it is let go.
@MainActor
final class WindowFrame: StagePage {
    // MARK: - Property
    var view: NSView { frameView }
    var inputRegion: [CGRect]? {
        get { frameView.region }
        set { frameView.region = newValue }
    }
    private(set) var isClosed = false
    private let frameView: FrameView

    // MARK: - Initializer
    init(_ id: Int, bar: Layout.Bar, hand: any FrameHand) {
        frameView = FrameView(id: id, bar: bar, hand: hand)
    }

    // MARK: - Public
    // Drawn for the window at `frame`, titled `title`, key or not.
    func draw(frame: Rect, title: String, key: Bool) {
        let shown = FrameView.Shown(frame: frame, title: title, key: key)
        guard frameView.shown != shown else { return }
        frameView.shown = shown
        frameView.needsDisplay = true
    }

    func close() {
        isClosed = true
    }
}

private final class FrameView: NSView {
    struct Shown: Equatable {
        let frame: Rect
        let title: String
        let key: Bool
    }

    // MARK: - Property
    override var isFlipped: Bool { true }
    var region: [CGRect]?
    var shown = Shown(frame: Rect(x: 0, y: 0, width: 0, height: 0), title: "", key: false)
    private let id: Int
    private let bar: Layout.Bar
    private weak var hand: (any FrameHand)?
    private var down: (at: CGPoint, edge: Layout.Edge?, bar: Bool)?

    // MARK: - Initializer
    init(id: Int, bar: Layout.Bar, hand: any FrameHand) {
        self.id = id
        self.bar = bar
        self.hand = hand
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Lifecycle
    override func draw(_ dirtyRect: NSRect) {
        let parts = Layout.partsOf(shown.frame)
        let body = NSBezierPath(roundedRect: parts.window.cg, xRadius: Layout.radius, yRadius: Layout.radius)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(shown.key ? 0.35 : 0.2)
        shadow.shadowBlurRadius = Layout.shadow / 2
        shadow.set()
        NSColor.windowBackgroundColor.setFill()
        body.fill()
        NSGraphicsContext.restoreGraphicsState()
        guard bar.style == .titled else { return }
        let title = NSAttributedString(string: shown.title, attributes: [
            .font: NSFont.titleBarFont(ofSize: 0),
            .foregroundColor: shown.key ? NSColor.labelColor : NSColor.secondaryLabelColor
        ])
        let room = Layout.titleBarOf(shown.frame, bar: bar).cg.insetBy(dx: bar.areaX, dy: 0)
        let size = title.size()
        let at = CGPoint(x: room.midX - size.width / 2, y: room.midY - size.height / 2)
        title.draw(with: CGRect(origin: at, size: size).intersection(room), options: [.truncatesLastVisibleLine])
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let at = convert(point, from: superview)
        guard bounds.contains(at), region.map({ $0.contains { $0.contains(at) } }) ?? true else { return nil }
        return self
    }

    override func mouseDown(with event: NSEvent) {
        let at = convert(event.locationInWindow, from: nil)
        let point = Point(x: at.x, y: at.y)
        let parts = Layout.partsOf(shown.frame)
        let edge = parts.edges.first { $0.rect.contains(point) }?.edge
        let onBar = edge == nil && Layout.titleBarOf(shown.frame, bar: bar).contains(point)
        if onBar, event.clickCount == 2 {
            down = nil
            hand?.doubleClick(id)
            return
        }
        down = (event.locationInWindow, edge, onBar)
        if edge == nil, !onBar { hand?.press(id) }
    }

    override func mouseUp(with event: NSEvent) {
        guard let down else { return }
        self.down = nil
        let to = event.locationInWindow
        let by = Point(x: (to.x - down.at.x).rounded(), y: (down.at.y - to.y).rounded())
        if let edge = down.edge {
            hand?.resize(id, edge: edge, by: by)
        } else if down.bar {
            if by == Point(x: 0, y: 0) { hand?.press(id) } else { hand?.move(id, by: by) }
        }
    }
}
