//
//  HostWindow.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// The host window: the app's own window the shell lays its pages in, titled, its content at a size given. Its frame
// is from the top left of the main display, in points, and it stands where it is put, on a display or off every one.
@MainActor
public final class HostWindow: NSObject {
    // MARK: - Property
    public let window: NSWindow
    // Whether showing it brings the app forward with the keyboard; a host under a test is never.
    public let activates: Bool

    public var title: String {
        get { window.title }
        set { window.title = newValue }
    }

    public var frame: CGRect {
        get { Self.flipped(window.frame) }
        set { window.setFrame(Self.flipped(newValue), display: true) }
    }

    public var contentSize: CGSize {
        window.contentView?.bounds.size ?? .zero
    }

    // MARK: - Initializer
    public init(size: CGSize, title: String, activates: Bool) {
        window = PlacedWindow(
            contentRect: CGRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        self.activates = activates
        super.init()
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        window.title = title
        window.center()
    }

    // MARK: - Public
    // Brought forward, given the keyboard and the app brought forward with it where it `activates`.
    public func show() {
        guard activates else { return }
        if window.isMiniaturized { window.deminiaturize(nil) }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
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
    // A rect from the main display's bottom left, as AppKit has it, from its top left, and back.
    private static func flipped(_ rect: CGRect) -> CGRect {
        let height = NSScreen.screens.first?.frame.height ?? 0

        return CGRect(x: rect.minX, y: height - rect.maxY, width: rect.width, height: rect.height)
    }
}

// Stands at the frame it is put at: where it goes is the shell's to say, so the system does not pull it onto a
// display as it is shown.
private final class PlacedWindow: NSWindow {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}
