//
//  WindowFrame.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// A normal window's frame, laid on the stage under its content at its surface (Layout.partsOf): the window's rounded
// body with its rim over its shadow, the title bar of a titled one with its title, dimmed while the window is not
// key, each in its look, and the rings round the top of its title bar (FrameView). A press on an edge's reach drags
// that edge, one on the title bar drags the window or, twice, double clicks it, and one on the body presses the
// window, each told to `hand` as it is let go.
@MainActor
final class WindowFrame: StagePage {
    // MARK: - Property
    var view: NSView { frameView }
    var inputRegion: [CGRect]? {
        get { frameView.region }
        set { frameView.region = newValue }
    }
    var rings: [String] { frameView.shown.rings }
    var handles: [WindowHandle] { frameView.handles }
    var key: Bool { frameView.shown.key }
    private(set) var isClosed = false
    private let frameView: FrameView

    // MARK: - Initializer
    init(_ id: Int, bar: Layout.Bar, hand: any FrameHand) {
        frameView = FrameView(id: id, bar: bar, hand: hand)
    }

    // MARK: - Public
    // The reaches that resize the window, each showing its resize cursor (FrameView.cursor).
    var reaches: [Layout.Reach] { frameView.reaches }

    // Drawn for the window at `frame`, titled `title`, key or not, ringed in the seat colours `rings`, in `look`.
    func draw(frame: Rect, title: String, key: Bool, rings: [String], look: FrameLook) {
        let shown = FrameView.Shown(frame: frame, title: title, key: key, rings: rings, look: look)
        guard frameView.shown != shown else { return }
        frameView.shown = shown
        frameView.needsDisplay = true
        frameView.window?.invalidateCursorRects(for: frameView)
        frameView.drawHandles()
    }

    // A press or let go of the main button of `seat` on it, at `frame` or as drawn (FrameView.pointed).
    func pointed(_ type: String, at point: Point, count: Int, by seat: String, frame: Rect? = nil) {
        frameView.pointed(type, at: point, count: count, by: seat, frame: frame)
    }

    // It shows `handles` (FrameView.show).
    func show(handles: [WindowHandle], reduced: Bool) {
        frameView.show(handles: handles, reduced: reduced)
    }

    func close() {
        isClosed = true
    }
}
