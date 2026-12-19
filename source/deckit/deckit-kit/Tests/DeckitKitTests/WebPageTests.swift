//
//  WebPageTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/19/26.
//

import Foundation
import Testing
import Deck
import DeckitWire
@testable import DeckitKit

// `shell.web`: a page's calls as the tells the shell's web channels hear, and what the shell tells of a page read
// and given to that page alone.
@Suite("Shell web")
@MainActor
struct WebPageTests {
    @Test("a page's calls are told on the shell's web channels under its id")
    func pageTells() throws {
        var told: [WebTold] = []
        let page = WebPage(id: 7, session: "web") { channel, body in
            told.append(WebTold(channel: channel.name, body: .object(body)))
        }

        try page.load("https://example.com/")
        try page.back()
        try page.reload()
        try page.find("deck", start: true)
        try page.mute(true)
        try page.permit(WebSiteAsk(id: 3, origin: "https://example.com", permissions: ["camera"]), allow: false)

        #expect(told.map(\.channel) == [
            Channels.WebEngine.load.name,
            Channels.WebEngine.navigate.name,
            Channels.WebEngine.navigate.name,
            Channels.WebEngine.find.name,
            Channels.WebEngine.mute.name,
            Channels.WebEngine.permit.name
        ])
        #expect(told[0].body == .object(["id": .number(7), "url": .string("https://example.com/")]))
        #expect(told[2].body == .object(["id": .number(7), "to": .string("reload")]))
        #expect(told[3].body == .object([
            "id": .number(7),
            "text": .string("deck"),
            "start": .bool(true),
            "back": .bool(false),
            "matchCase": .bool(false)
        ]))
        #expect(told[5].body == .object(["id": .number(7), "ask": .number(3), "allow": .bool(false)]))
    }

    @Test("a page laid in a view asks its place in the view's window, hidden as the view goes or when empty")
    func pageLaid() throws {
        var told: [WebTold] = []
        let page = WebPage(id: 4, session: "web") { channel, body in
            told.append(WebTold(channel: channel.name, body: .object(body)))
        }
        let frame = CGRect(x: 10, y: 52, width: 300, height: 200)

        DeckitWebView.lay(page, window: 2, frame: frame, visible: true)
        DeckitWebView.lay(page, window: nil, frame: frame, visible: true)
        DeckitWebView.lay(page, window: 2, frame: .zero, visible: true)
        DeckitWebView.lay(page, window: 2, frame: frame, visible: false)
        try page.focus(true)
        try page.zoom(1.5)
        page.closed()
        DeckitWebView.lay(page, window: 2, frame: frame, visible: true)

        let rect: JSONValue = .object([
            "x": .number(10),
            "y": .number(52),
            "width": .number(300),
            "height": .number(200)
        ])
        #expect(told.map(\.channel) == [
            Channels.WebEngine.place.name,
            Channels.WebEngine.place.name,
            Channels.WebEngine.place.name,
            Channels.WebEngine.focus.name,
            Channels.WebEngine.zoom.name
        ])
        #expect(told[0].body == .object([
            "id": .number(4),
            "window": .number(2),
            "frame": rect,
            "visible": .bool(true)
        ]))
        let zero: JSONValue = .object(["x": .number(0), "y": .number(0), "width": .number(0), "height": .number(0)])
        let window: JSONValue = .number(2)
        #expect(told[1].body == .object(["id": .number(4), "window": window, "frame": zero, "visible": .bool(false)]))
        #expect(told[2].body == .object(["id": .number(4), "window": window, "frame": rect, "visible": .bool(false)]))
        #expect(told[3].body == .object(["id": .number(4), "on": .bool(true)]))
        #expect(told[4].body == .object(["id": .number(4), "factor": .number(1.5)]))
    }

    @Test("the state the shell tells reads whole, a member left out as a blank page has it")
    func stateRead() {
        let state = WebPageState(.object([
            "url": .string("https://example.com/a"),
            "title": .string("A"),
            "loading": .bool(true),
            "canGoBack": .bool(true),
            "blank": .bool(false),
            "failure": .object(["url": .string("https://example.com/b"), "kind": .string("refused")])
        ]))

        #expect(state.url == "https://example.com/a")
        #expect(state.title == "A")
        #expect(state.isLoading)
        #expect(state.canGoBack)
        #expect(!state.canGoForward)
        #expect(!state.isBlank)
        #expect(state.failure == WebLoadFailure(url: "https://example.com/b", kind: "refused"))
        #expect(WebPageState(.null) == .blankPage)
    }

    @Test("what the shell tells of a page goes to that page alone, and a closed page hears and tells no more")
    func heardByPage() throws {
        let web = ShellWeb(nil)
        let first = web.adopt(1, session: "web")
        let second = web.adopt(2, session: "files")
        var titles: [String] = []
        var found: [WebFound] = []
        var asks: [WebSiteAsk] = []
        var closes = 0
        first.onChange = { state in titles.append(state.title) }
        first.onFound = { result in found.append(result) }
        second.onAsk = { ask in asks.append(ask) }
        second.onClose = { closes += 1 }

        let changed = Channels.WebEngine.changed.name
        web.heard(changed, .object(["id": .number(1), "state": .object(["title": .string("A")])]))
        web.heard(changed, .object(["id": .number(9), "state": .object(["title": .string("B")])]))
        web.heard(
            Channels.WebEngine.found.name,
            .object(["id": .number(1), "matches": .number(4), "active": .number(2)])
        )
        web.heard(Channels.WebEngine.asking.name, .object([
            "id": .number(2),
            "ask": .number(5),
            "origin": .string("https://example.com"),
            "permissions": .array([.string("microphone")])
        ]))
        web.heard(Channels.WebEngine.closed.name, .object(["id": .number(2)]))
        web.heard(Channels.WebEngine.closed.name, .object(["id": .number(2)]))

        #expect(titles == ["A"])
        #expect(first.state.title == "A")
        #expect(found == [WebFound(matches: 4, active: 2)])
        #expect(asks == [WebSiteAsk(id: 5, origin: "https://example.com", permissions: ["microphone"])])
        #expect(closes == 1)
        #expect(second.isClosed)
        #expect(throws: DeckitError.self) { try second.reload() }
    }

    @Test("a press on a page laid in a window is told as that window's, and one laid nowhere tells nothing")
    func pressedInWindow() {
        let web = ShellWeb(nil)
        let laid = web.adopt(1, session: "web")
        _ = web.adopt(2, session: "web")
        var pressed: [Int] = []
        web.onPressed = { window in pressed.append(window) }

        try? laid.place(window: 7, frame: CGRect(x: 0, y: 0, width: 10, height: 10), visible: true)
        web.heard(Channels.WebEngine.pressed.name, .object(["id": .number(1)]))
        web.heard(Channels.WebEngine.pressed.name, .object(["id": .number(2)]))

        #expect(laid.window == 7)
        #expect(pressed == [7])
    }

    @Test("the pages open close as the lifecycle ends, and a page with no handle refuses its calls")
    func endCloses() throws {
        let web = ShellWeb(nil)
        let page = web.adopt(3, session: "web")
        var closes = 0
        page.onClose = { closes += 1 }

        #expect(throws: DeckitError.self) { try page.load("https://example.com/") }
        web.end()

        #expect(closes == 1)
        #expect(page.isClosed)
    }

    @Test("what the shell tells of a page before its id is answered is handed on as it is held")
    func earlyNoticesKept() {
        let web = ShellWeb(nil)
        web.heard(Channels.WebEngine.changed.name, .object([
            "id": .number(3),
            "state": .object(["title": .string("Early"), "url": .string("https://example.com/")])
        ]))
        #expect(web.pages[3] == nil)

        let page = web.adopt(3, session: "files")
        #expect(page.state.title == "Early")
        #expect(page.state.url == "https://example.com/")

        web.heard(Channels.WebEngine.closed.name, .object(["id": .number(3)]))
        #expect(page.isClosed)
        #expect(web.adopt(4, session: "files").state.title == "")
    }

    @Test("a refused certificate, a notification, a window opened and what a page captures reach that page")
    func noticesHeard() {
        let web = ShellWeb(nil)
        let page = web.adopt(1, session: "files")
        var certificates: [WebCertificate] = []
        var notifications: [WebNotification] = []
        page.onCertificateRefused = { certificate in certificates.append(certificate) }
        page.onNotification = { notification in notifications.append(notification) }

        web.heard(Channels.WebEngine.refused.name, .object([
            "id": .number(1),
            "certificate": .object([
                "url": .string("https://bad.example/"),
                "host": .string("bad.example"),
                "error": .string("expired")
            ])
        ]))
        web.heard(Channels.WebEngine.notified.name, .object([
            "id": .number(1),
            "notification": .number(8),
            "title": .string("Done"),
            "body": .string("Saved"),
            "silent": .bool(true)
        ]))
        web.heard(Channels.WebEngine.changed.name, .object([
            "id": .number(1),
            "state": .object(["capture": .object(["camera": .bool(true), "screen": .bool(true)])])
        ]))
        web.heard(Channels.WebEngine.opening.name, .object([
            "id": .number(1),
            "page": .number(6),
            "url": .string("https://example.com/new"),
            "activates": .bool(true)
        ]))

        #expect(certificates == [WebCertificate(
            url: "https://bad.example/",
            host: "bad.example",
            error: "expired",
            fingerprint: "",
            subject: "",
            issuer: ""
        )])
        #expect(notifications == [WebNotification(id: 8, title: "Done", body: "Saved", isSilent: true)])
        #expect(page.state.capture.capturesCamera)
        #expect(page.state.capture.capturesScreen)
        #expect(!page.state.capture.capturesMicrophone)
        #expect(web.pages[6]?.session == "files")
    }

    @Test("a link out, a window opened and a download are answered by the page, and as the web side does unanswered")
    func asksAnswered() async throws {
        var told: [WebTold] = []
        var opened: [String] = []
        let record = { (channel: Channel, body: [JSONName: JSONValue]) in
            told.append(WebTold(channel: channel.name, body: .object(body)))
        }
        let page = WebPage(
            id: 2,
            session: "web",
            tell: record,
            elsewhere: { url, activates in opened.append("\(url) \(activates)") }
        )

        await page.leaving(["url": .string("https://example.com/a")])
        page.shouldLeave = { url in url.hasSuffix("/a") }
        await page.leaving(["url": .string("https://example.com/a")])
        await page.leaving(["url": .string("https://example.com/b")])
        await page.saving(["ask": .number(4), "name": .string("a.zip")])
        page.shouldDownload = { ask in ask.name != "b.zip" }
        await page.saving(["ask": .number(5), "name": .string("b.zip")])
        let refused = WebPage(id: 6, session: "web", tell: record)
        await page.opening(refused, WebOpening(page: 6, url: "https://example.com/w", activates: false))
        await page.opening(nil, WebOpening(page: nil, url: "about:blank", activates: true))
        page.openWindow = { window, _ in window.id == 7 }
        let taken = WebPage(id: 7, session: "web", tell: record)
        await page.opening(taken, WebOpening(page: 7, url: "https://example.com/t", activates: true))
        try page.click(WebNotification(id: 8, title: "Done", body: "", isSilent: false))

        #expect(opened == ["https://example.com/a true", "https://example.com/a true", "https://example.com/w false"])
        #expect(told.map(\.body) == [
            .object(["id": .number(2), "ask": .number(4), "save": .bool(true)]),
            .object(["id": .number(2), "ask": .number(5), "save": .bool(false)]),
            .object(["id": .number(6)]),
            .object(["id": .number(2), "notification": .number(8)])
        ])
        #expect(told.map(\.channel) == [
            Channels.WebEngine.save.name,
            Channels.WebEngine.save.name,
            Channels.WebEngine.close.name,
            Channels.WebEngine.clickNotification.name
        ])
    }
}
