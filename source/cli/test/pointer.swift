//
//  pointer.swift
//  deckit test
//

import AppKit
import WebKit

// Two pages in one window that stands off every screen and answers as key, the one over the other taking the pointer
// in a region alone: each move is handed to every page's tracking areas, as AppKit hands one, and each page tells the
// enters and leaves its document heard.
final class KeyWindow: NSWindow {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
}

@MainActor
func page(in container: NSView) -> WebPageView {
    let view = WebPageView(frame: container.bounds, configuration: WKWebViewConfiguration())
    container.addSubview(view)
    view.loadHTMLString(
        """
        <style>#box { position: fixed; inset: 0 }</style><div id="box"></div>
        <script>
        window.heard = [];
        for (const type of ['pointerenter', 'pointerleave'])
            document.getElementById('box').addEventListener(type, () => heard.push(type));
        </script>
        """,
        baseURL: nil
    )
    return view
}

@MainActor
func heard(_ view: WKWebView) async -> String {
    (try? await view.evaluateJavaScript("heard.splice(0).join(' ')")) as? String ?? "no answer"
}

@MainActor
func move(in window: NSWindow, to point: CGPoint, over views: [WebPageView]) async {
    guard let event = NSEvent.mouseEvent(
        with: .mouseMoved,
        location: point,
        modifierFlags: [],
        timestamp: ProcessInfo.processInfo.systemUptime,
        windowNumber: window.windowNumber,
        context: nil,
        eventNumber: 0,
        clickCount: 0,
        pressure: 0
    ) else {
        return
    }
    for view in views {
        for area in view.trackingAreas where area.options.contains(.mouseMoved) {
            guard let owner = area.owner as? NSObject, !(owner is PointerRelay) else { continue }
            owner.perform(#selector(NSResponder.mouseMoved(with:)), with: event)
        }
    }
    try? await Task.sleep(for: .milliseconds(300))
}

@MainActor
func run() async {
    NSApplication.shared.setActivationPolicy(.prohibited)
    let window = KeyWindow(
        contentRect: CGRect(x: -20000, y: -20000, width: 400, height: 300),
        styleMask: [.borderless],
        backing: .buffered,
        defer: false
    )
    let container = NSView(frame: CGRect(x: 0, y: 0, width: 400, height: 300))
    window.contentView = container
    let under = page(in: container)
    let over = page(in: container)
    over.inputRegion = [CGRect(x: 0, y: 0, width: 100, height: 40)]
    window.orderFront(nil)
    NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
    try? await Task.sleep(for: .milliseconds(1500))

    let inRegion = CGPoint(x: 50, y: 280)
    let offRegion = CGPoint(x: 250, y: 100)
    var failed: [String] = []
    var count = 0
    func check(_ name: String, _ seen: (over: String, under: String), _ expected: (over: String, under: String)) {
        count += 1
        if seen != expected { failed.append("FAIL \(name): over '\(seen.over)' under '\(seen.under)'") }
    }
    await move(in: window, to: inRegion, over: [under, over])
    check(
        "a move in the region of the page over enters that page alone",
        (await heard(over), await heard(under)),
        ("pointerenter", "")
    )
    for (holder, name) in [(under, "the page under"), (over, "the page over")] {
        window.makeFirstResponder(holder)
        await move(in: window, to: offRegion, over: [under, over])
        check(
            "with the keyboard in \(name), a move off the region leaves the page over and enters the one under",
            (await heard(over), await heard(under)),
            ("pointerleave", "pointerenter")
        )
        await move(in: window, to: inRegion, over: [under, over])
        check(
            "with the keyboard in \(name), a move back into the region leaves the page under and enters the one over",
            (await heard(over), await heard(under)),
            ("pointerenter", "pointerleave")
        )
    }
    for line in failed { print(line) }
    print("\(count - failed.count) of \(count) pointer checks passed")
    exit(failed.isEmpty ? 0 : 1)
}

Task { @MainActor in await run() }
RunLoop.main.run()
