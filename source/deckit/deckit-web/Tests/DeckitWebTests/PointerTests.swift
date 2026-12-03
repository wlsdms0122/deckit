//
//  PointerTests.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Testing
import WebKit
@testable import DeckitWeb

// The pointer leaving a page for another laid over or under it in one window, which the engine tells a document only
// in a key window, from cli/test/pointer.js: two pages in a window that stands off every screen and answers as key,
// the one over the other taking the pointer in a region alone; each move is handed to every page's tracking areas, as
// AppKit hands one, and each page tells the enters and leaves its document heard.
@MainActor
@Suite(.serialized)
struct PointerTests {
    // MARK: - Property
    private final class KeyWindow: NSWindow {
        override var isKeyWindow: Bool { true }
        override var isMainWindow: Bool { true }
    }

    private static let inRegion = CGPoint(x: 50, y: 280)
    private static let offRegion = CGPoint(x: 250, y: 100)

    // MARK: - Test
    @Test("a move in the region of the page over enters that page alone, and the pointer goes between the pages")
    func between() async throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let window = KeyWindow(
            contentRect: CGRect(x: -20000, y: -20000, width: 400, height: 300),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        let container = NSView(frame: CGRect(x: 0, y: 0, width: 400, height: 300))
        window.contentView = container
        let under = Self.page(in: container)
        let over = Self.page(in: container)
        over.inputRegion = [CGRect(x: 0, y: 0, width: 100, height: 40)]
        window.orderFront(nil)
        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
        defer { window.orderOut(nil) }
        try await Task.sleep(for: .milliseconds(1500))

        await Self.move(in: window, to: Self.inRegion, over: [under, over])
        var seen = (over: await Self.heard(over), under: await Self.heard(under))
        #expect(
            seen.over == "pointerenter" && seen.under == "",
            "a move in the region of the page over enters that page alone"
        )
        for (holder, name) in [(under, "the page under"), (over, "the page over")] {
            window.makeFirstResponder(holder)
            await Self.move(in: window, to: Self.offRegion, over: [under, over])
            seen = (over: await Self.heard(over), under: await Self.heard(under))
            #expect(
                seen.over == "pointerleave" && seen.under == "pointerenter",
                Comment(
                    rawValue: "with the keyboard in \(name), a move off the region leaves the page over and enters "
                        + "the one under"
                )
            )
            await Self.move(in: window, to: Self.inRegion, over: [under, over])
            seen = (over: await Self.heard(over), under: await Self.heard(under))
            #expect(
                seen.over == "pointerenter" && seen.under == "pointerleave",
                Comment(
                    rawValue: "with the keyboard in \(name), a move back into the region leaves the page under and "
                        + "enters the one over"
                )
            )
        }
    }

    // MARK: - Private
    private static func page(in container: NSView) -> WebPageView {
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

    // What the page's document heard since it was last asked, in order.
    private static func heard(_ view: WKWebView) async -> String {
        (try? await view.evaluateJavaScript("heard.splice(0).join(' ')")) as? String ?? "no answer"
    }

    // A move to `point`, handed to each tracking area of `views` that takes moves but the page's own relay's.
    private static func move(in window: NSWindow, to point: CGPoint, over views: [WebPageView]) async {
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
}
