//
//  OverlayPageTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Foundation
import Testing
import WebKit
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
    // MARK: - Property
    private static let open = "((name) => { const asking = new XMLHttpRequest(); asking.open('POST', '/', false); "
        + "asking.send(JSON.stringify({ channel: 'opening', body: { name }, document: 'a', after: 0 })); "
        + "return window.open('', name); })('deckit-overlay')"

    // MARK: - Test
    @Test("a page opens its overlay by the name answered, once, and finds it again by that name",
          .timeLimit(.minutes(1)))
    func opens() async throws {
        // Given
        let (passage, page, web, attach) = try await Self.loaded(stage: Stage())
        let refused = try await web.evaluateJavaScript("\(Self.open) === null") as? Bool

        // When
        let answer = await Self.askOverlay(passage, page)
        let opened = try await web.evaluateJavaScript("window.overlay = \(Self.open); window.overlay !== null") as? Bool
        let again = try await web.evaluateJavaScript("\(Self.open) === window.overlay") as? Bool

        // Then
        #expect(refused == true, "a page opens no window before main allows it its overlay")
        #expect(
            answer == .object(["value": .object(["name": .string("deckit-overlay")])]),
            "a page is answered its overlay's name"
        )
        #expect(opened == true && again == true, "a page opens its overlay once, and finds it again by its name")
        page.close()
        withExtendedLifetime(attach) {}
    }

    @Test("a mod's page is laid under its window on the stage, its overlay over it while it shows anything",
          .timeLimit(.minutes(1)))
    func laidUnderItsWindow() async throws {
        // Given
        let stage = Stage()
        let host = HostWindow(kind: .titled, size: CGSize(width: 1280, height: 800), title: "Host", activates: false)
        host.frame = CGRect(origin: CGPoint(x: -10000, y: -10000), size: host.frame.size)
        host.hide()
        stage.place(in: host)
        let (passage, page, web, attach) = try await Self.loaded(stage: stage)
        _ = await Self.askOverlay(passage, page)
        _ = try await web.evaluateJavaScript("window.overlay = \(Self.open); window.overlay !== null")

        // When
        attach.desktop.open(
            1,
            mod: "a",
            name: nil,
            page: page,
            size: Size(width: 400, height: 300),
            minimum: Size(width: 0, height: 0),
            bar: Layout.Bar(),
            title: "a",
            activates: false
        )
        let alone = Self.pages(stage)
        let state = JSONValue.object([
            "shows": .bool(true), "focused": .bool(false), "regions": .array([]), "materials": .array([])
        ])
        passage.page(page, told: .object(["channel": .string(Channels.ShellOverlay.state.name), "payload": state]))
        let over = Self.pages(stage)

        // Then
        #expect(alone.map(\.page) == [ObjectIdentifier(page)], "a mod's page is laid under its window")
        #expect(page.view.superview != nil, "a mod's page is put on the stage")
        #expect(over.count == 2 && over.first?.page == ObjectIdentifier(page), "its overlay is laid over it")
        #expect(over.first?.frame == over.last?.frame, "its overlay is laid at its rect")
        page.close()
        stage.lay([])
        host.close()
        withExtendedLifetime(attach) {}
    }

    // MARK: - Private
    // A mod's real page in a window off screen that is never shown, in an app that is never activated, its shell on
    // `stage`, its document loaded.
    private static func loaded(
        stage: any DesktopStage
    ) async throws -> (Passage, DeckitWeb.ModPage, WKWebView, Attach) {
        let identity = Identity()
        let folder = FileManager.default.temporaryDirectory.appending(path: "overlay-page-\(UUID().uuidString)")
        let passage = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        let attach = Attach(
            folders: RecordingMachine(),
            reveal: RecordingMachine(),
            floating: RecordingMachine(),
            keys: RecordingMachine(),
            stage: stage
        )
        try attach.bind(passage.layerChannels)
        NSApplication.shared.setActivationPolicy(.prohibited)
        let window = NSWindow(
            contentRect: NSRect(x: -10000, y: -10000, width: 400, height: 300),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        let page = DeckitWeb.ModPage(mod: "a", folder: folder, store: UUID(), script: "")
        let web = try #require(page.view as? WKWebView)
        page.listener = passage
        identity.add(page, mod: PageMod(id: "a", granted: []))
        window.contentView?.addSubview(page.view)
        web.loadHTMLString("<p>a</p>", baseURL: page.address)
        while web.isLoading { try await Task.sleep(for: .milliseconds(20)) }

        return (passage, page, web, attach)
    }

    // Main asked for the page's overlay, as deckit's page script asks.
    private static func askOverlay(_ passage: Passage, _ page: DeckitWeb.ModPage) async -> JSONValue {
        let asked = JSONValue.object(["channel": .string(Channels.ShellOverlay.open.name), "payload": .object([:])])
        return await passage.page(page, asked: asked, sync: true)
    }

    // The pages laid on `stage`, bottom to top, each with its frame.
    // The pages laid on the stage but the windows' frames and buttons.
    private static func pages(_ stage: Stage) -> [(page: ObjectIdentifier, frame: Rect)] {
        stage.laid.compactMap { laid in
            guard case let .page(page, frame, _, _, _, _) = laid, !(page is WindowFrame), !(page is WindowButtons)
            else { return nil }
            return (ObjectIdentifier(page), frame)
        }
    }
}
