//
//  FrameView.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

final class FrameView: NSView {
    struct Shown: Equatable {
        let frame: Rect
        let title: String
        let key: Bool
        let look: FrameLook
    }

    // MARK: - Property
    override var isFlipped: Bool { true }
    var region: [CGRect]?
    var shown = Shown(frame: Rect(x: 0, y: 0, width: 0, height: 0), title: "", key: false, look: FrameLook([:]))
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
        let look = shown.look
        let cast = shown.key ? look.keyShadow : look.shadow
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = cast.colour
        shadow.shadowOffset = NSSize(width: 0, height: -cast.y)
        shadow.shadowBlurRadius = cast.blur / 2
        shadow.set()
        look.ground.setFill()
        body.fill()
        NSGraphicsContext.restoreGraphicsState()
        let rim = NSBezierPath(
            roundedRect: parts.window.cg.insetBy(dx: 0.5, dy: 0.5),
            xRadius: Layout.radius - 0.5,
            yRadius: Layout.radius - 0.5
        )
        look.rim.setStroke()
        rim.stroke()
        guard bar.style == .titled else { return }
        let title = NSAttributedString(string: shown.title, attributes: [
            .font: NSFont.titleBarFont(ofSize: look.titleSize),
            .foregroundColor: shown.key ? look.title : look.mutedTitle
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
