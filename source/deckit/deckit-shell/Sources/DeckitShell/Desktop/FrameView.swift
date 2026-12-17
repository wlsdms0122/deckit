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
        let rings: [String] // the colour of each seat whose key window it is, in the order they sat
        let look: FrameLook
    }

    // MARK: - Property
    private static let stroke: Double = 2
    override var isFlipped: Bool { true }
    var region: [CGRect]?
    var shown = Shown(frame: Rect(x: 0, y: 0, width: 0, height: 0), title: "", key: false, rings: [],
                     look: FrameLook([:]))
    private let id: Int
    private let bar: Layout.Bar
    private weak var hand: (any FrameHand)?
    // by seat, `at` on the stage and `origin` the frame's top left on it as it was pressed
    private var downs: [String: (at: Point, origin: Point, edge: Layout.Edge?, bar: Bool)] = [:]
    private var resizing: [String: Rect] = [:] // by seat, the frame the window had as it pressed an edge's reach
    private var carrying: Set<String> = [] // the seats whose title bar drag has begun to move the window
    // The handles the window shows (WindowHandle), drawn as they come, move and go (drawHandles).
    private(set) var handles: [WindowHandle] = []
    private var reducedMotion = true
    private var lines: [String: CAShapeLayer] = [:] // by seat, the line its handle is drawn in
    private var alongs: [String: Double] = [:] // by seat, how far along the outline its handle's middle is drawn
    // The reaches that resize the window as it is drawn, none where it is not resizable.
    var reaches: [Layout.Reach] { bar.enabled[.zoom] == true ? Layout.partsOf(shown.frame).edges : [] }

    // MARK: - Initializer
    init(id: Int, bar: Layout.Bar, hand: any FrameHand) {
        self.id = id
        self.bar = bar
        self.hand = hand
        super.init(frame: .zero)
        wantsLayer = true
        addTrackingArea(
            NSTrackingArea(
                rect: .zero,
                options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                owner: self,
                userInfo: nil
            )
        )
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
        drawRings()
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

    override func resetCursorRects() {
        for reach in reaches { addCursorRect(reach.rect.cg, cursor: Self.cursor(reach.edge)) }
    }

    override func mouseDown(with event: NSEvent) {
        machinePointed(event)
        pointed("down", at: pointOf(event), count: event.clickCount, by: Desktop.local)
    }

    override func mouseDragged(with event: NSEvent) {
        machinePointed(event)
        pointed("move", at: heldPointOf(event), count: 1, by: Desktop.local)
    }

    override func mouseUp(with event: NSEvent) {
        machinePointed(event)
        pointed("up", at: heldPointOf(event), count: 1, by: Desktop.local)
    }

    override func mouseMoved(with event: NSEvent) {
        machinePointed(event)
    }

    override func mouseExited(with event: NSEvent) {
        machinePointed(event)
    }

    // MARK: - Public
    // The window shows `handles`, each moving as Electron's does unless `reduced` motion is asked for.
    func show(handles: [WindowHandle], reduced: Bool) {
        reducedMotion = reduced
        guard handles != self.handles else { return }
        self.handles = handles
        drawHandles()
    }

    // Each handle a dash of the window's outline (Layout.outlineOf) in its seat's colour about where its pointer is:
    // one that comes thickens in there, one shown goes there the short way round, or stands there at once on an
    // outline of another size, and one gone thins out where it was. Nothing moves while reduced motion is asked for.
    func drawHandles() {
        guard let layer else { return }
        let size = Size(width: shown.frame.width, height: shown.frame.height)
        let length = Layout.outlineOf(size).length
        let path = Self.outlinePathOf(size)
        let shownBySeat = Dictionary(handles.map { ($0.seat, $0) }) { first, _ in first }
        for seat in shownBySeat.keys where lines[seat] == nil {
            let line = CAShapeLayer()
            line.fillColor = nil
            line.lineCap = .round
            line.lineWidth = 0
            line.opacity = 0
            layer.addSublayer(line)
            lines[seat] = line
        }
        for (seat, line) in lines {
            let handle = shownBySeat[seat]
            let resized = line.path != path
            CATransaction.begin()
            CATransaction.setDisableActions(reducedMotion || (resized && handle != nil))
            CATransaction.setAnimationDuration(Self.fade)
            CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeOut))
            Self.still {
                line.frame = CGRect(x: Layout.shadow, y: Layout.shadow, width: size.width, height: size.height)
                line.path = path
            }
            if let handle {
                let along = Layout.alongOf(size, edge: handle.edge, point: handle.point)
                let comes = line.opacity == 0
                let turns = comes || length == 0 ? 0 : (((alongs[seat] ?? along) - along) / length).rounded()
                alongs[seat] = along + turns * length
                let place = {
                    line.strokeColor = (self.shown.look.seats[handle.colour] ?? .controlAccentColor).cgColor
                    line.lineDashPattern = [
                        NSNumber(value: Layout.handleLength),
                        NSNumber(value: max(0, length - Layout.handleLength))
                    ]
                    line.lineDashPhase = Layout.handleLength / 2 - along - turns * length
                }
                if comes { Self.still(place) } else { place() }
                line.lineWidth = Layout.handleThickness
                line.opacity = 1
            } else {
                line.lineWidth = 0
                line.opacity = 0
            }
            CATransaction.commit()
        }
    }
    // A press (`down`), move with it held (`move`) or let go (`up`) of the main button of `seat` at `point` from the
    // top left as it was pressed, `count` the press's, on the window at `frame`, or as it is drawn where nil: each
    // seat's press is held apart until its let go, and an edge's reach pressed resizes the window as it moves, its
    // title bar moves it.
    func pointed(_ type: String, at point: Point, count: Int, by seat: String, frame: Rect? = nil) {
        let frame = frame ?? shown.frame
        let origin = Layout.partsOf(frame).rect
        let from = type == "down" ? Point(x: origin.x, y: origin.y) : downs[seat]?.origin
        guard let from else { return }
        let onStage = Point(x: point.x + from.x, y: point.y + from.y)
        if type == "down" {
            let edge = Layout.partsOf(frame).edges.first { $0.rect.contains(point) }?.edge
            let onBar = edge == nil && Layout.titleBarOf(frame, bar: bar).contains(point)
            if onBar, count == 2 {
                downs[seat] = nil
                hand?.doubleClick(id, by: seat)
                return
            }
            downs[seat] = (onStage, from, edge, onBar)
            resizing[seat] = edge == nil ? nil : frame
            if edge == nil, !onBar { hand?.press(id, by: seat) }
            return
        }
        if type == "move", let down = downs[seat], let edge = down.edge {
            let by = Point(x: (onStage.x - down.at.x).rounded(), y: (onStage.y - down.at.y).rounded())
            hand?.resize(id, edge: edge, from: resizing[seat], by: by, phase: .changed, seat: seat)
            return
        }
        if type == "move", let down = downs[seat], down.bar {
            let by = Point(x: (onStage.x - down.at.x).rounded(), y: (onStage.y - down.at.y).rounded())
            if !carrying.contains(seat) {
                guard by != Point(x: 0, y: 0) else { return }
                carrying.insert(seat)
                hand?.move(id, .began, by: Point(x: 0, y: 0), pressed: nil, seat: seat)
            }
            hand?.move(id, .changed, by: by, pressed: nil, seat: seat)
            return
        }
        guard type == "up", let down = downs.removeValue(forKey: seat) else { return }
        let by = Point(x: (onStage.x - down.at.x).rounded(), y: (onStage.y - down.at.y).rounded())
        if let edge = down.edge {
            hand?.resize(id, edge: edge, from: resizing.removeValue(forKey: seat), by: by, phase: .ended, seat: seat)
        } else if carrying.remove(seat) != nil {
            hand?.move(id, .ended, by: by, pressed: nil, seat: seat)
        } else if down.bar {
            if by == Point(x: 0, y: 0) { hand?.press(id, by: seat) } else { hand?.move(id, by: by, seat: seat) }
        }
    }

    // The cursor the pointer shows on the reach of `edge`.
    static func cursor(_ edge: Layout.Edge) -> NSCursor {
        if #available(macOS 15.0, *) { return .frameResize(position: position(edge), directions: .all) }
        switch edge {
        case .left, .right:
            return .resizeLeftRight

        case .top, .bottom:
            return .resizeUpDown

        default:
            return .crosshair
        }
    }

    // MARK: - Private
    // How long a handle takes to come, go and move: the kit's press fade (--deckit-press-fade).
    private static let fade: Double = 0.127

    // `change` made at once, in the transaction it is made in.
    private static func still(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }

    // The line of Layout.outlineOf for a window `size` big, from its top left: closed, clockwise from the left end of
    // its top side.
    private static func outlinePathOf(_ size: Size) -> CGPath {
        let (inset, radius) = (Layout.handleIn, Layout.handleRadius)
        let (left, top) = (inset, inset)
        let (right, bottom) = (size.width - inset, size.height - inset)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: left + radius, y: top))
        path.addArc(tangent1End: CGPoint(x: right, y: top), tangent2End: CGPoint(x: right, y: bottom), radius: radius)
        path.addArc(tangent1End: CGPoint(x: right, y: bottom), tangent2End: CGPoint(x: left, y: bottom), radius: radius)
        path.addArc(tangent1End: CGPoint(x: left, y: bottom), tangent2End: CGPoint(x: left, y: top), radius: radius)
        path.addArc(tangent1End: CGPoint(x: left, y: top), tangent2End: CGPoint(x: right, y: top), radius: radius)
        path.closeSubpath()
        return path
    }
    @available(macOS 15.0, *)
    private static func position(_ edge: Layout.Edge) -> NSCursor.FrameResizePosition {
        switch edge {
        case .top: .top
        case .bottom: .bottom
        case .left: .left
        case .right: .right
        case .topLeft: .topLeft
        case .topRight: .topRight
        case .bottomLeft: .bottomLeft
        case .bottomRight: .bottomRight
        }
    }

    // Each ring round the window's top edge, as tall as its title bar and fading out down it, in its seat's colour: the
    // seats that share it side by side along it, each over its share (Marks.sharesOf).
    private func drawRings() {
        guard !shown.rings.isEmpty, let context = NSGraphicsContext.current?.cgContext else { return }
        let window = Layout.partsOf(shown.frame).window.cg
        let outer = CGRect(x: window.minX - Self.stroke, y: window.minY - Self.stroke,
                           width: window.width + 2 * Self.stroke, height: bar.height)
        let edge = outer.insetBy(dx: Self.stroke / 2, dy: Self.stroke / 2)
        let radius = Layout.radius + Self.stroke / 2
        let path = CGMutablePath()
        path.move(to: CGPoint(x: edge.minX, y: outer.maxY))
        path.addArc(tangent1End: CGPoint(x: edge.minX, y: edge.minY), tangent2End: CGPoint(x: edge.maxX, y: edge.minY),
                    radius: radius)
        path.addArc(tangent1End: CGPoint(x: edge.maxX, y: edge.minY), tangent2End: CGPoint(x: edge.maxX, y: outer.maxY),
                    radius: radius)
        path.addLine(to: CGPoint(x: edge.maxX, y: outer.maxY))
        let fade = CGGradient(colorsSpace: nil, colors: [NSColor.black.cgColor, NSColor.clear.cgColor] as CFArray,
                              locations: [0.4, 1])
        for (at, name) in shown.rings.enumerated() {
            let share = Marks.sharesOf(shown.rings.count, at)
            let from = outer.minX + outer.width * share.before / 100
            let to = outer.maxX - outer.width * share.after / 100
            context.saveGState()
            context.clip(to: CGRect(x: from, y: outer.minY, width: to - from, height: outer.height))
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            context.addPath(path)
            context.setLineWidth(Self.stroke)
            context.setStrokeColor((shown.look.seats[name] ?? .controlAccentColor).cgColor)
            context.strokePath()
            context.setBlendMode(.destinationIn)
            if let fade {
                context.drawLinearGradient(fade, start: CGPoint(x: 0, y: outer.minY),
                                           end: CGPoint(x: 0, y: outer.maxY), options: [])
            }
            context.endTransparencyLayer()
            context.restoreGState()
        }
    }

    // The machine's pointer of `event`, from the top left of the window's frame.
    private func machinePointed(_ event: NSEvent) {
        let at = pointOf(event)
        hand?.machinePointed(id, at: Point(x: at.x - Layout.shadow, y: at.y - Layout.shadow))
    }

    // The pointer of `event`, held from the person's press, from the top left of the frame as it was pressed.
    private func heldPointOf(_ event: NSEvent) -> Point {
        let at = pointOf(event)
        let origin = Layout.partsOf(shown.frame).rect
        guard let pressed = downs[Desktop.local]?.origin else { return at }
        return Point(x: at.x + origin.x - pressed.x, y: at.y + origin.y - pressed.y)
    }

    private func pointOf(_ event: NSEvent) -> Point {
        let at = convert(event.locationInWindow, from: nil)
        return Point(x: at.x, y: at.y)
    }
}
