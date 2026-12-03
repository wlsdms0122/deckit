//
//  OverlayPageTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Foundation
import Testing
import Deck
import DeckitWire
import DeckitSystem
import DeckitWeb
@testable import DeckitShell

// The overlay a mod's real page opens beside itself, in a window off screen that is never shown, in an app that is
// never activated: the page asks main for its overlay through the passage, then opens it by the name answered, told
// on `opening` first as deckit's page script tells it.
@Suite("Overlay on a page", .serialized)
@MainActor
struct OverlayPageTests {
    // MARK: - Test
    @Test("a page opens its overlay by the name answered, once, and finds it again by that name",
          .timeLimit(.minutes(1)))
    func opens() async throws {
        // Given
        let identity = Identity()
        let folder = FileManager.default.temporaryDirectory.appending(path: "overlay-page-\(UUID().uuidString)")
        let passage = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        let attach = Attach(folders: RecordingMachine(), reveal: RecordingMachine(), stage: Stage())
        try attach.bind(passage.layerChannels)
        NSApplication.shared.setActivationPolicy(.prohibited)
        let window = NSWindow(
            contentRect: NSRect(x: -10000, y: -10000, width: 400, height: 300),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        let page = DeckitWeb.ModPage(mod: "a", folder: folder, store: UUID(), script: "")
        page.listener = passage
        identity.add(page, mod: PageMod(id: "a", granted: []))
        window.contentView?.addSubview(page.view)
        page.view.loadHTMLString("<p>a</p>", baseURL: page.address)
        while page.view.isLoading { try await Task.sleep(for: .milliseconds(20)) }
        let open = "((name) => { const asking = new XMLHttpRequest(); asking.open('POST', '/', false); "
            + "asking.send(JSON.stringify({ channel: 'opening', body: { name }, document: 'a', after: 0 })); "
            + "return window.open('', name); })('deckit-overlay')"
        let refused = try await page.view.evaluateJavaScript("\(open) === null") as? Bool

        // When
        let asked = JSONValue.object(["channel": .string(Channels.ShellOverlay.open.name), "payload": .object([:])])
        let answer = await passage.page(page, asked: asked, sync: true)
        let opened = try await page.view.evaluateJavaScript(
            "window.overlay = \(open); window.overlay !== null"
        ) as? Bool
        let again = try await page.view.evaluateJavaScript("\(open) === window.overlay") as? Bool

        // Then
        #expect(refused == true, "a page opens no window before main allows it its overlay")
        #expect(answer == .object(["value": .string("deckit-overlay")]), "a page is answered its overlay's name")
        #expect(opened == true && again == true, "a page opens its overlay once, and finds it again by its name")
        page.close()
    }
}
