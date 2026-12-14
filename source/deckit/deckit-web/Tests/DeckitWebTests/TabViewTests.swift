//
//  TabViewTests.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/14/26.
//

import AppKit
import Testing
import WebKit
@testable import DeckitWeb

// A web page's view takes the keyboard of its window only as it is given it or pressed: neither a site focusing its
// own element nor the window making it first responder takes it from the view that has it.
@MainActor
@Suite(.serialized)
struct TabViewTests {
    // MARK: - Test
    @Test("a web page's view takes the keyboard only as it is given it")
    func takesKeyboardGiven() async throws {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        let holder = NSTextView(frame: NSRect(x: 0, y: 0, width: 400, height: 100))
        let tab = TabView(frame: NSRect(x: 0, y: 100, width: 400, height: 200))
        var focused = 0
        tab.focused = { focused += 1 }
        window.contentView?.addSubview(holder)
        window.contentView?.addSubview(tab)
        window.makeFirstResponder(holder)
        #expect(window.firstResponder === holder, "the view beside it has the keyboard first")

        tab.loadHTMLString("<input autofocus><script>document.querySelector('input').focus()</script>", baseURL: nil)
        try await Task.sleep(for: .milliseconds(1500))
        #expect(window.firstResponder === holder, "a site focusing its own element leaves the keyboard where it is")

        window.makeFirstResponder(tab)
        #expect(window.firstResponder === holder, "the window making it first responder does not move the keyboard")

        tab.takeKeyboard()
        #expect(window.firstResponder === tab && focused == 1, "given the keyboard, it takes it and tells it")
    }
}
