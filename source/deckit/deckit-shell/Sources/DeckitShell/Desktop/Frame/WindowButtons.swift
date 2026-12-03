//
//  WindowButtons.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// A normal window's buttons, laid over its content at the window's top left: close, minimize and zoom where the bar
// stands them (Layout.buttonsOf), coloured where they act and the window is key, grey otherwise. A press let go on a
// button clicks it (`hand`).
@MainActor
final class WindowButtons: StagePage {
    // MARK: - Property
    var view: NSView { buttonsView }
    var inputRegion: [CGRect]? {
        get { buttonsView.region }
        set { buttonsView.region = newValue }
    }
    private(set) var isClosed = false
    private let buttonsView: ButtonsView

    // MARK: - Initializer
    init(_ id: Int, bar: Layout.Bar, hand: any FrameHand) {
        buttonsView = ButtonsView(id: id, bar: bar, hand: hand)
    }

    // MARK: - Public
    // The room the buttons take from the window's top left, and where each takes a press.
    static func roomOf(_ bar: Layout.Bar) -> (size: Size, input: [Rect]) {
        let rooms = Layout.buttonsOf(bar).map(\.rect)
        let width = (rooms.last.map { $0.x + $0.width } ?? 0)
        return (Size(width: width, height: bar.y + Layout.buttonSize), rooms)
    }

    func draw(key: Bool) {
        guard buttonsView.key != key else { return }
        buttonsView.key = key
        buttonsView.needsDisplay = true
    }

    func close() {
        isClosed = true
    }
}

private final class ButtonsView: NSView {
    // MARK: - Property
    override var isFlipped: Bool { true }
    var region: [CGRect]?
    var key = false
    private let id: Int
    private let bar: Layout.Bar
    private weak var hand: (any FrameHand)?
    private var down: Layout.Button?

    private static let colours: [Layout.Button: NSColor] = [
        .close: .systemRed,
        .minimize: .systemYellow,
        .zoom: .systemGreen
    ]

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
        for (button, rect) in Layout.buttonsOf(bar) {
            let acts = key && bar.enabled[button] == true
            (acts ? Self.colours[button] ?? .systemGray : NSColor.tertiaryLabelColor).setFill()
            NSBezierPath(ovalIn: rect.cg).fill()
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let at = convert(point, from: superview)
        guard bounds.contains(at), region.map({ $0.contains { $0.contains(at) } }) ?? true else { return nil }
        return self
    }

    override func mouseDown(with event: NSEvent) {
        down = buttonAt(event)
    }

    override func mouseUp(with event: NSEvent) {
        guard let button = down, buttonAt(event) == button else { return }
        down = nil
        hand?.click(id, button)
    }

    // MARK: - Private
    private func buttonAt(_ event: NSEvent) -> Layout.Button? {
        let at = convert(event.locationInWindow, from: nil)
        return Layout.buttonsOf(bar).first { $0.rect.contains(Point(x: at.x, y: at.y)) }?.button
    }
}
