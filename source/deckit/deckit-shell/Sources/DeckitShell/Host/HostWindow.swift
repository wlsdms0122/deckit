//
//  HostWindow.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// A window of the app's the shell lays its pages in, its content the whole window at a size given. Its frame is from
// the top left of the main display, in points, and it stands where it is put, on a display or off every one.
@MainActor
public final class HostWindow: NSObject {
    // `titled`: under a transparent bar across its top that holds the window's buttons and draws no title.
    // `floating`: clear, with no bar, edge or shadow, over every app, on every workspace and over one in full screen,
    // taking the keyboard without bringing the app forward.
    public enum Kind: Sendable {
        case titled
        case floating
    }

    // The bar over a titled window's content: its height, and the width its buttons take from the window's left
    // edge, with as much room after them as before.
    public struct Bar: Equatable, Sendable {
        public let height: CGFloat
        public let controlsWidth: CGFloat
    }

    // MARK: - Property
    // The first button's left edge in the bar; the three buttons' width, first left to last right.
    private static let buttonsLeft: CGFloat = 20
    private static let buttonsWidth: CGFloat = 52
    public static let bar = Bar(height: 52, controlsWidth: buttonsLeft * 2 + buttonsWidth)

    public let window: NSWindow
    // Whether showing it brings the app forward with the keyboard; a host under a test is never.
    public let activates: Bool

    public var title: String {
        get { window.title }
        set {
            window.title = newValue
            layButtons()
        }
    }

    public var frame: CGRect {
        get { Self.flipped(window.frame) }
        set { window.setFrame(Self.flipped(newValue), display: true) }
    }

    // Whether a view may take its keyboard (KeyGated); nil, any.
    var mayTake: ((NSView, NSView?) -> Bool)? {
        get { (window as? any KeyGated)?.mayTake }
        set { (window as? any KeyGated)?.mayTake = newValue }
    }

    public var contentSize: CGSize {
        window.contentView?.bounds.size ?? .zero
    }

    // MARK: - Initializer
    public init(kind: Kind, size: CGSize, title: String, activates: Bool) {
        let rect = CGRect(origin: .zero, size: size)
        switch kind {
        case .titled:
            window = PlacedWindow(
                contentRect: rect,
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden

        case .floating:
            let panel = PlacedPanel(
                contentRect: rect,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.level = .floating
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel.hidesOnDeactivate = false
            panel.becomesKeyOnlyIfNeeded = false
            window = panel
        }
        self.activates = activates
        super.init()
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        window.title = title
        window.center()
        window.delegate = self
        layButtons()
    }

    // MARK: - Public
    // Brought forward and given the keyboard where it `activates`: a titled window brings the app forward with it, a
    // floating one does not.
    public func show() {
        guard activates else { return }
        if window.isMiniaturized { window.deminiaturize(nil) }
        if !(window is NSPanel) { NSApp.activate(ignoringOtherApps: true) }
        window.makeKeyAndOrderFront(nil)
        layButtons()
    }

    public func hide() {
        window.orderOut(nil)
    }

    public func close() {
        window.close()
    }

    // Its top left stays where it is.
    public func setContentSize(_ size: CGSize) {
        let top = window.frame.maxY
        var frame = window.frameRect(forContentRect: CGRect(origin: window.frame.origin, size: size))
        frame.origin.y = top - frame.height
        window.setFrame(frame, display: true)
    }

    // MARK: - Private
    // The buttons from `buttonsLeft`, centred on a bar as tall as `bar`. AppKit lays the bar again
    // as the window is shown, retitled or resized, so this follows each.
    private func layButtons() {
        guard let close = window.standardWindowButton(.closeButton),
            let minimize = window.standardWindowButton(.miniaturizeButton),
            let zoom = window.standardWindowButton(.zoomButton),
            let bar = close.superview?.superview
        else {
            return
        }

        let spacing = minimize.frame.minX - close.frame.minX
        let height = Self.bar.height
        bar.frame = CGRect(x: 0, y: window.frame.height - height, width: window.frame.width, height: height)
        for (index, button) in [close, minimize, zoom].enumerated() {
            let y = (height - button.frame.height) / 2
            button.setFrameOrigin(CGPoint(x: Self.buttonsLeft + CGFloat(index) * spacing, y: y.rounded()))
        }
    }

    // A rect from the main display's bottom left, as AppKit has it, from its top left, and back.
    private static func flipped(_ rect: CGRect) -> CGRect {
        let height = NSScreen.screens.first?.frame.height ?? 0

        return CGRect(x: rect.minX, y: height - rect.maxY, width: rect.width, height: rect.height)
    }
}

extension HostWindow: NSWindowDelegate {
    // MARK: - Lifecycle
    public func windowDidResize(_ notification: Notification) {
        layButtons()
    }
}
