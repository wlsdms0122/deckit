//
//  WebPagesTests.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/3/26.
//

import AppKit
import Foundation
import Network
import Testing
import WebKit
import Deck
import DeckitWire
import DeckitSystem
@testable import DeckitWeb

// The web pages a mod's page shows, over the passage, from cli/test/web.js: the mod's page is a fake that keeps what
// main tells it, and its web pages load files the test writes in its own folder, never shown.
@MainActor
@Suite(.serialized)
struct WebPagesTests {
    // MARK: - Property
    private let folder = FileManager.default.temporaryDirectory.appending(path: "web-pages-tests-\(UUID().uuidString)")
    private let identity = Identity()
    private let keeping = Keeping()
    private let machine = Machine()

    // MARK: - Test
    @Test("what loads, and where")
    func verdicts() {
        // Given
        let verdict = { (to: String, from: String, inPage: Bool, followed: Bool, files: Bool) in
            Site.verdict(to: to, from: from, inPage: inPage, followed: followed, files: files)
        }

        // Then
        #expect(verdict("https://example.com", "", false, false, false) == .load)
        #expect(verdict("file:///a/a.txt", "", true, false, true) == .load)
        #expect(verdict("file:///a/a.txt", "", false, false, true) == .refuse)
        #expect(verdict("file:///a/a.txt", "", true, false, false) == .refuse)
        #expect(verdict("deckit://plain.mod/", "", true, false, true) == .refuse)
        #expect(verdict("https://a.com", "file:///a/a.html", true, false, true) == .leave)
        #expect(verdict("https://b.com", "https://a.com", true, false, false) == .load)
        #expect(verdict("zoommtg://x", "https://a.com", true, true, false) == .load)
        #expect(verdict("zoommtg://x", "https://a.com", true, false, false) == .refuse)
    }

    @Test("a load that fails is told by its kind, or none for a load stopped or refused")
    func failureKinds() {
        #expect(LoadFailure.kind(of: -1009) == "no-connection")
        #expect(LoadFailure.kind(of: -1003) == "host-not-found")
        #expect(LoadFailure.kind(of: -1004) == "refused")
        #expect(LoadFailure.kind(of: -1001) == "timed-out")
        #expect(LoadFailure.kind(of: -1100) == "other")
        #expect(LoadFailure.kind(of: -999) == nil)
        #expect(LoadFailure.kind(of: -1202) == nil)
    }

    @Test(
        "a web page loads, goes back and forward, tells its address, title and failure, and is its mod's alone",
        .timeLimit(.minutes(1))
    )
    func navigation() async throws {
        // Given
        let (web, files, plain) = try make()
        let first = try write("one.html", title: "One")
        let second = try write("two.html", title: "Two")
        let id = try web.show(in: files, session: "main")

        // When
        files.tell(Channels.WebEngine.load.name, ["id": .number(Double(id)), "url": .string(first.absoluteString)])
        let one = try await files.state(of: id) { state in state["title"] == .string("One") && !loading(state) }
        plain.tell(Channels.WebEngine.load.name, ["id": .number(Double(id)), "url": .string(second.absoluteString)])
        files.tell(Channels.WebEngine.load.name, ["id": .number(Double(id)), "url": .string(second.absoluteString)])
        let two = try await files.state(of: id) { state in state["title"] == .string("Two") && !loading(state) }
        files.tell(Channels.WebEngine.navigate.name, ["id": .number(Double(id)), "to": .string("back")])
        let back = try await files.state(of: id) { state in state["title"] == .string("One") && !loading(state) }
        files.tell(Channels.WebEngine.navigate.name, ["id": .number(Double(id)), "to": .string("forward")])
        let forward = try await files.state(of: id) { state in state["title"] == .string("Two") && !loading(state) }
        let missing = folder.appending(path: "none.html")
        files.tell(Channels.WebEngine.load.name, ["id": .number(Double(id)), "url": .string(missing.absoluteString)])
        let failed = try await files.state(of: id) { state in state["failure"] != .null && !loading(state) }
        files.tell(Channels.WebEngine.navigate.name, ["id": .number(Double(id)), "to": .string("back")])
        let behind = try await files.state(of: id) { state in state["failure"] == .null }
        let told = files.told.count
        plain.tell(Channels.WebEngine.state.name, ["id": .number(Double(id))])
        files.tell(Channels.WebEngine.state.name, ["id": .number(Double(id))])
        try await Task.sleep(for: .milliseconds(100))

        // Then
        #expect(one["url"] == .string(first.absoluteString) && one["canGoBack"] == .bool(false))
        #expect(two["url"] == .string(second.absoluteString), "a mod never loads another's web page")
        #expect(two["canGoBack"] == .bool(true) && two["canGoForward"] == .bool(false))
        #expect(back["canGoForward"] == .bool(true))
        #expect(forward["url"] == .string(second.absoluteString))
        #expect(failed["failure"] == .object(["url": .string(missing.absoluteString), "kind": .string("other")]))
        #expect(failed["url"] == .string(second.absoluteString) && failed["canGoBack"] == .bool(true))
        #expect(behind["title"] == .string("Two"), "a page held at a failure goes back to what it showed")
        #expect(files.told.count == told + 1 && plain.told.isEmpty, "a page's state is told only to its mod's page")
    }

    @Test("a window at no address is a blank page, a file never loads in one, and it goes with its document")
    func windows() async throws {
        // Given
        let (web, files, plain) = try make()
        let file = try write("one.html", title: "One")

        // When
        let window = { (name: String, url: String) in
            await files.ask(
                Channels.WebEngine.window.name,
                ["name": .string(name), "url": .string(url), "title": .string("")]
            )
        }
        let blank = await window("main", "")
        let filed = await window("main", file.absoluteString)
        let misnamed = await window("A", "")
        try await Task.sleep(for: .milliseconds(200))
        let id = try #require(filed.members?["value"]).number
        files.close()

        // Then
        #expect(blank.members?["value"] == .number(1))
        #expect(web.view(of: 2)?.url == nil, "a file never loads in a window")
        #expect(misnamed.members?["error"]?.members?["kind"] == .string("INVALID_ARGUMENT"))
        #expect(web.view(of: 1) == nil && web.view(of: 2) == nil && id == 2)
        #expect(files.told.filter { message in message.channel == Channels.WebEngine.closed.name }.count == 2)
        #expect(plain.told.isEmpty)
    }

    @Test("a page laid in a window of its mod's shows at the frame its view asks, in that window's content alone")
    func laidInWindow() async throws {
        // Given
        let (web, files, plain) = try make()
        let content = FlippedView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        web.windowContent = { page, window in
            page === files && window == 3 ? (content, content) : nil
        }
        let shown = await files.ask(Channels.WebEngine.show.name, ["name": .string("main"), "url": .string("")])
        let id = try #require(shown.members?["value"]?.number)
        let place = { (window: Int, visible: Bool) -> [JSONName: JSONValue] in
            let frame: JSONValue = .object([
                "x": .number(10),
                "y": .number(40),
                "width": .number(200),
                "height": .number(100)
            ])
            return [
                "id": .number(Double(id)),
                "window": .number(Double(window)),
                "frame": frame,
                "visible": .bool(visible)
            ]
        }
        let view = try #require(web.view(of: id))
        let hidden = view.isHidden

        // When
        files.tell(Channels.WebEngine.place.name, place(3, true))
        let laid = (view.superview === content, view.frame, view.isHidden)
        files.tell(Channels.WebEngine.zoom.name, ["id": .number(Double(id)), "factor": .number(1.25)])
        plain.tell(Channels.WebEngine.zoom.name, ["id": .number(Double(id)), "factor": .number(2)])
        let zoom = view.pageZoom
        files.tell(Channels.WebEngine.place.name, place(9, true))

        // Then
        #expect(hidden, "a page shown is hidden until it is placed")
        #expect(laid.0 && laid.1 == NSRect(x: 10, y: 40, width: 200, height: 100) && !laid.2)
        #expect(zoom == 1.25, "another page's zoom is not heard")
        #expect(view.isHidden, "a window of no content of the page's hides it")
        #expect(web.isLaid(view))
    }

    @Test("a press on a page laid in a page that is no mod's web page is told to that page alone")
    func pressTold() async throws {
        // Given
        let (web, files, plain) = try make()
        let shown = await files.ask(Channels.WebEngine.show.name, ["name": .string("main"), "url": .string("")])
        let id = try #require(shown.members?["value"]?.number)
        let view = try #require(web.view(of: id) as? TabView)

        // When
        view.pressed()

        // Then
        #expect(files.heard(on: Channels.WebEngine.pressed).map { told in told["id"] } == [.number(Double(id))])
        #expect(plain.told.isEmpty)
    }

    @Test("a site asks the mod showing it, once per question, and has only what it is let have")
    func asking() async throws {
        // Given
        let (web, files, plain) = try make(granted: ["system.site-permissions"])
        let id = try web.show(in: files, session: "main")
        let other = try web.show(in: plain, session: "main")
        let request = { (page: Embedder, id: Int, origin: String, permissions: [String]) in
            Task { await web.request(from: page, id: id, origin: origin, permissions: permissions) }
        }

        // When
        let first = request(files, id, "https://a.com", ["camera"])
        let second = request(files, id, "https://a.com", ["camera"])
        let question = try await files.asked(1)
        plain.tell(Channels.WebEngine.permit.name, ["ask": question["ask"] ?? .null, "allow": .bool(true)])
        files.tell(Channels.WebEngine.permit.name, ["ask": question["ask"] ?? .null, "allow": .bool(true)])
        let joined = (await first.value, await second.value)
        let undecided = await request(plain, other, "https://a.com", ["camera"]).value
        _ = await allow(files, [entry("https://a.com", "microphone")])
        let kept = await request(files, id, "https://a.com", ["microphone"]).value
        let pending = request(files, id, "https://a.com", ["geolocation"])
        _ = try await files.asked(2)
        files.tell(Channels.WebEngine.close.name, ["id": .number(Double(id))])

        // Then
        #expect(question["id"] == .number(Double(id)) && question["permissions"] == .array([.string("camera")]))
        #expect(joined.0 && joined.1, "a page asking again joins the question up, answered by the mod showing it")
        #expect(!undecided, "a mod without system.site-permissions refuses")
        #expect(kept, "what was allowed is not asked again")
        #expect(await pending.value == false, "a question whose page goes is refused")
        #expect(files.heard(on: Channels.WebEngine.asking).count == 2)
    }

    @Test("what a site may have: unasked, asked, checked, never, and what the system guards")
    func permits() async throws {
        // Given
        let (web, files, _) = try make(granted: ["system.site-permissions"])
        let id = try web.show(in: files, session: "main")
        let session = WebSession(mod: "files", name: "main")
        let request = { (origin: String, permissions: [String]) in
            await web.request(from: files, id: id, origin: origin, permissions: permissions)
        }
        _ = await allow(files, [entry("https://a.com", "notifications")])

        // Then
        #expect(web.permits(nil, origin: "https://b.com", name: "fullscreen"))
        #expect(!web.permits(session, origin: "https://b.com", name: "midi"))
        #expect(web.permits(session, origin: "https://a.com", name: "notifications"))
        #expect(!web.permits(WebSession(mod: "files", name: "other"), origin: "https://a.com", name: "notifications"))
        #expect(!web.permits(session, origin: "https://b.com", name: "notifications"))
        #expect(web.permitted(session, name: "notifications") == ["https://a.com"])
        #expect(await request("https://a.com", []) == false)
        #expect(await request("https://a.com", ["camera", "midi"]) == false)
        #expect(await request("https://a.com", ["fullscreen"]))
        #expect(web.permits(session, origin: "https://a.com", name: "local-network-access"))
        #expect(await request("https://a.com", ["local-network-access"]) == false)
        #expect(!web.permits(session, origin: "https://a.com", name: "clipboard-write"))
        #expect(!web.permits(nil, origin: "https://a.com", name: "clipboard-write"))
        #expect(await request("https://a.com", ["clipboard-write"]) == false)
        #expect(await request("https://a.com", ["clipboard-read"]) == false)
        _ = await allow(files, [entry("https://a.com", "clipboard-read")])
        #expect(!web.permits(session, origin: "https://a.com", name: "clipboard-read"))
        #expect(web.permitted(session, name: "clipboard-read").isEmpty)
        #expect(files.heard(on: Channels.WebEngine.asking).isEmpty, "what the system guards is refused unasked")

        // When
        let clipboard = ["system.files", "system.site-permissions", "system.clipboard-read", "system.clipboard-write"]
        identity.add(files, mod: PageMod(id: "files", granted: clipboard))

        // Then
        #expect(web.permits(session, origin: "https://a.com", name: "clipboard-write"))
        #expect(await request("https://a.com", ["clipboard-write"]))
        #expect(web.permitted(session, name: "clipboard-read") == ["https://a.com"])
        let reading = Task { await request("https://b.com", ["clipboard-read"]) }
        let question = try await files.asked(1)
        files.tell(Channels.WebEngine.permit.name, ["ask": question["ask"] ?? .null, "allow": .bool(true)])
        #expect(await reading.value && question["permissions"] == .array([.string("clipboard-read")]))
    }

    @Test("a mod lets a site have what it is asked for and takes it back, and a misfit changes nothing")
    func allowing() async throws {
        // Given
        let (web, files, plain) = try make(granted: ["system.site-permissions"])
        let session = WebSession(mod: "files", name: "main")
        let kind = { (answer: JSONValue) in answer.members?["error"]?.members?["kind"] }
        let misfits: [[JSONValue]] = [
            [
                entry("https://b.com", "camera"),
                entry("https://b.com", "fullscreen")
            ],
            [entry("https://b.com/page", "camera")],
            [entry("https://b.com", "open:https")],
            [entry("https://b.com", "open:")],
            [.object(["origin": .string("https://b.com")])],
            [.string("https://b.com")]
        ]

        // When
        _ = await allow(files, [entry("https://a.com", "notifications")])
        let revoked = await files.ask(
            Channels.WebEngine.revoke.name,
            ["name": .string("main"), "entries": .array([entry("https://a.com", "notifications")])]
        )
        var refused: [JSONValue?] = []
        for entries in misfits { refused.append(kind(await allow(files, entries))) }
        let app = await allow(files, [entry("https://b.com", "open:zoommtg")])
        let misnamed = await files.ask(Channels.WebEngine.revoke.name, ["name": .string("A"), "entries": .array([])])
        let unpermitted = await allow(plain, [])

        // Then
        #expect(kind(revoked) == nil && !web.permits(session, origin: "https://a.com", name: "notifications"))
        #expect(refused.allSatisfy { kind in kind == .string("INVALID_ARGUMENT") })
        #expect(!web.permits(session, origin: "https://b.com", name: "camera"), "a misfit lets nothing")
        #expect(app.members?["value"] == .null && web.permitted(session, name: "open:zoommtg") == ["https://b.com"])
        #expect(kind(misnamed) == .string("INVALID_ARGUMENT"))
        #expect(kind(unpermitted) != nil, "a mod without system.site-permissions lets nothing")
    }

    @Test(
        "a download is asked of the mod showing it, written under its name made unique, kept, opened and forgotten",
        .timeLimit(.minutes(1))
    )
    func downloads() async throws {
        // Given
        let old = JSONValue.object(["id": .string("old"), "state": .string("downloading")])
        keeping.values["web-downloads"] = .object(["files": .array([old])])
        let (web, files, plain) = try make(granted: ["system.file-handlers"])
        let downloads = folder.appending(path: "downloads")
        try FileManager.default.createDirectory(at: downloads, withIntermediateDirectories: true)
        let report = folder.appending(path: "report.deckitdata")
        try Data("a,b\n1,2\n".utf8).write(to: report)
        let id = try web.show(in: files, session: "main")
        let load = {
            files.tell(Channels.WebEngine.load.name, ["id": .number(Double(id)), "url": .string(report.absoluteString)])
        }
        let save = { (page: Embedder, ask: [JSONName: JSONValue], save: Bool) in
            page.tell(Channels.WebEngine.save.name, ["ask": ask["ask"] ?? .null, "save": .bool(save)])
        }
        let finished = { (download: [JSONName: JSONValue]) in download["state"] == .string("finished") }

        // When
        load()
        let refused = try await files.heard(on: Channels.WebEngine.saving, 1)
        save(files, refused, false)
        load()
        let asked = try await files.heard(on: Channels.WebEngine.saving, 2)
        save(plain, asked, true)
        save(files, asked, true)
        let first = try await files.heard(on: Channels.WebEngine.downloaded, 1, finished)
        load()
        save(files, try await files.heard(on: Channels.WebEngine.saving, 3), true)
        let second = try await files.heard(on: Channels.WebEngine.downloaded, 2, finished)
        let listed = await files.ask(Channels.WebEngine.downloads.name, [:])
        let others = await plain.ask(Channels.WebEngine.downloads.name, [:])
        let opened = await files.ask(Channels.WebEngine.openDownload.name, ["id": first["id"] ?? .null])
        let removed = await files.ask(Channels.WebEngine.removeDownload.name, ["id": first["id"] ?? .null])
        let again = await files.ask(Channels.WebEngine.removeDownload.name, ["id": first["id"] ?? .null])

        // Then
        let written = downloads.appending(path: "report.deckitdata")
        #expect(refused["name"] == .string("report.deckitdata") && refused["url"] == .string(report.absoluteString))
        #expect(refused["id"] == .number(Double(id)))
        #expect(try String(contentsOf: written, encoding: .utf8) == "a,b\n1,2\n")
        #expect(first["path"] == .string(written.path) && second["name"] == .string("report (2).deckitdata"))
        #expect(
            !FileManager.default.fileExists(atPath: downloads.appending(path: "report (3).deckitdata").path),
            "one refused is not written"
        )
        let told = files.heard(on: Channels.WebEngine.downloaded)
        #expect(told.allSatisfy { download in download["path"] != .string("") }, "one refused is not told")
        let ids = listed.members?["value"]?.items?.compactMap { download in download.members?["id"] }
        #expect(ids == [second["id"], first["id"], .string("old")].compactMap { id in id })
        let quit = listed.members?["value"]?.items?.last?.members
        #expect(quit?["state"] == .string("failed") && quit?["error"] == .string("Deckit quit before it finished."))
        #expect(others.members?["value"] == .array([]), "a mod has only its own downloads")
        #expect(opened.members?["value"] == .bool(true) && machine.opened == [written.path])
        #expect(removed.members?["value"] == .bool(true) && again.members?["value"] == .bool(false))
        #expect(keeping.values["web-downloads"]?.members?["files"]?.items?.count == 2)
    }

    @Test(
        "a web page tells its icon, sound and capture, is muted, and finds a text around the page",
        .timeLimit(.minutes(1))
    )
    func pageState() async throws {
        // Given
        let (web, files, plain) = try make()
        let page = folder.appending(path: "fruit.html")
        let html = "<!doctype html><link rel=icon href=icon.png><title>Fruit</title><p>apple apple Apple</p>"
        try Data(html.utf8).write(to: page)
        let id = try web.show(in: files, session: "main")
        let find = { (text: String, start: Bool, back: Bool, matchCase: Bool) in
            files.tell(Channels.WebEngine.find.name, [
                "id": .number(Double(id)),
                "text": .string(text),
                "start": .bool(start),
                "back": .bool(back),
                "matchCase": .bool(matchCase)
            ])
        }
        let found = { (count: Int) in try await files.heard(on: Channels.WebEngine.found, count) }

        // When
        files.tell(Channels.WebEngine.load.name, ["id": .number(Double(id)), "url": .string(page.absoluteString)])
        let loaded = try await files.state(of: id) { state in state["icon"] != .string("") && !loading(state) }
        plain.tell(Channels.WebEngine.mute.name, ["id": .number(Double(id)), "on": .bool(true)])
        files.tell(Channels.WebEngine.mute.name, ["id": .number(Double(id)), "on": .bool(true)])
        let muted = try await files.state(of: id) { state in state["muted"] == .bool(true) }
        find("apple", true, false, false)
        let first = try await found(1)
        find("apple", false, false, false)
        let second = try await found(2)
        find("apple", false, true, false)
        let back = try await found(3)
        find("Apple", true, false, true)
        let cased = try await found(4)
        find("pear", true, false, false)
        let none = try await found(5)

        // Then
        #expect(loaded["icon"] == .string(folder.appending(path: "icon.png").absoluteString))
        #expect(loaded["audible"] == .bool(false) && loaded["muted"] == .bool(false))
        let idle = JSONValue.object(["camera": .bool(false), "microphone": .bool(false), "screen": .bool(false)])
        #expect(loaded["capture"] == idle)
        #expect(muted["muted"] == .bool(true))
        #expect(first["matches"] == .number(3) && first["active"] == .number(1) && first["id"] == .number(Double(id)))
        #expect(second["active"] == .number(2) && back["active"] == .number(1))
        #expect(cased["matches"] == .number(1) && none["matches"] == .number(0) && none["active"] == .number(0))
        #expect(plain.told.isEmpty, "a mod reaches only its own web pages")
    }

    @Test(
        "a session's fetch carries its cookies and is refused by kind, a clear empties it, a trust is checked",
        .timeLimit(.minutes(1))
    )
    func sessionCalls() async throws {
        // Given
        let (web, files, _) = try make(granted: ["system.network", "system.certificates"])
        defer { withExtendedLifetime(web) {} }
        let server = try await Server.start()
        defer { server.stop() }
        let kind = { (answer: JSONValue) in answer.members?["error"]?.members?["kind"] }
        let fetch = { (session: String, url: String) in
            await files.ask(
                Channels.WebEngine.fetch.name,
                [
                    "name": .string(session),
                    "url": .string(url),
                    "method": .string("GET"),
                    "headers": .array([.array([.string("x-asked"), .string("yes")])]),
                    "redirect": .string("follow")
                ]
            )
        }
        let clear = { (session: String) in
            await files.ask(Channels.WebEngine.clear.name, ["name": .string(session)])
        }
        let trust = { (entries: [JSONValue]) in
            await files.ask(Channels.WebEngine.trust.name, ["name": .string("main"), "entries": .array(entries)])
        }
        let body = { (answer: JSONValue) -> String in
            guard case let .string(text) = answer.members?["value"]?.members?["body"] else { return "" }
            return String(decoding: Data(base64Encoded: text) ?? Data(), as: UTF8.self)
        }

        // When
        let notWeb = await fetch("main", "file:///etc/hosts")
        _ = await clear("never")
        let neverRecorded = keeping.values["web-sessions"]
        let fetched = await fetch("main", "\(server.address)/set")
        let echoed = await fetch("main", "\(server.address)/echo")
        let redirected = await fetch("main", "\(server.address)/redirect")
        let tooLarge = await fetch("main", "\(server.address)/large")
        server.stop()
        let unanswered = await fetch("main", "\(server.address)/echo")
        let recorded = keeping.values["web-sessions"]
        let restarted = try await Server.start()
        defer { restarted.stop() }
        let cleared = await clear("main")
        let after = await fetch("main", "\(restarted.address)/echo")
        let misfit = await trust([
            .object(["host": .string("a.com"), "fingerprint": .string("f")]),
            .object(["host": .string("b.com")])
        ])
        let fits = await trust([.object(["host": .string("a.com"), "fingerprint": .string("f"), "more": .number(1)])])

        // Then
        #expect(kind(notWeb) == .string("INVALID_ARGUMENT"))
        #expect(neverRecorded == nil, "a session never used is not recorded by a clear")
        #expect(fetched.members?["value"]?.members?["status"] == .number(200))
        #expect(body(echoed) == "cookie: a=1; asked: yes", "a fetch sends the cookies the session keeps")
        #expect(redirected.members?["value"]?.members?["redirected"] == .bool(true))
        #expect(body(redirected).hasPrefix("cookie"), "a redirect followed answers what it led to")
        #expect(kind(tooLarge) == .string("QUOTA_EXCEEDED"))
        #expect(kind(unanswered) == .string("REFUSED"))
        #expect(unanswered.members?["error"]?.members?["stage"] == .string("call"))
        #expect(recorded == .object(["files": .array([.string("main")])]), "a session fetched with is kept")
        #expect(kind(cleared) == nil && body(after) == "cookie: ; asked: yes", "a clear empties the session")
        #expect(kind(misfit) == .string("INVALID_ARGUMENT") && kind(fits) == nil)
    }

    @Test("what a mod kept of the web is told, and erased with its data, another's kept", .timeLimit(.minutes(1)))
    func keeps() async throws {
        // Given
        let finished: JSONValue = .object(["id": .string("1"), "state": .string("finished")])
        keeping.values["web-downloads"] = .object(["files": .array([finished])])
        let granted = ["system.network", "system.certificates", "system.site-permissions"]
        let (web, files, plain) = try make(granted: granted)
        let server = try await Server.start()
        defer { server.stop() }
        let session = WebSession(mod: "files", name: "web")
        let fetch = { (url: String) in
            await files.ask(
                Channels.WebEngine.fetch.name,
                [
                    "name": .string("web"),
                    "url": .string(url),
                    "method": .string("GET"),
                    "headers": .array([]),
                    "redirect": .string("follow")
                ]
            )
        }

        // When
        _ = try web.show(in: files, session: "web")
        _ = try web.show(in: plain, session: "web")
        let shown = keeping.values["web-sessions"]
        _ = await fetch("\(server.address)/set")
        _ = await files.ask(
            Channels.WebEngine.allow.name,
            ["name": .string("web"), "entries": .array([entry("https://a.com", "camera")])]
        )
        _ = await files.ask(
            Channels.WebEngine.trust.name,
            [
                "name": .string("web"),
                "entries": .array([.object(["host": .string("a.com"), "fingerprint": .string("f")])])
            ]
        )
        let keptBefore = web.kept("files") && !web.kept("none")
        await web.erase("files")
        let sessions = keeping.values["web-sessions"]
        let downloads = keeping.values["web-downloads"]
        let keptAfter = web.kept("files")
        let echoed = await fetch("\(server.address)/echo")
        let body = { (answer: JSONValue) -> String in
            guard case let .string(text) = answer.members?["value"]?.members?["body"] else { return "" }
            return String(decoding: Data(base64Encoded: text) ?? Data(), as: UTF8.self)
        }

        // Then
        #expect(shown == .object(["files": .array([.string("web")]), "plain": .array([.string("web")])]))
        #expect(keptBefore, "the web keeps something of a mod whose session it kept, and nothing of another")
        #expect(sessions == .object(["plain": .array([.string("web")])]), "a mod's sessions go, another's stay")
        #expect(downloads == .object([:]), "a mod's downloads go with its data")
        #expect(!keptAfter && !web.permits(session, origin: "https://a.com", name: "camera"))
        #expect(body(echoed) == "cookie: ; asked: ", "what a mod's sessions stored goes with its data")
    }

    @Test(
        "an app's address is asked of the mod as the going frame's site, opened once allowed; a popup is a page handed",
        .timeLimit(.minutes(1))
    )
    func goingOut() async throws {
        // Given
        let (web, files, _) = try make(granted: ["system.site-permissions"])
        defer { withExtendedLifetime(web) {} }
        let server = try await Server.start()
        defer { server.stop() }
        let unpressed = folder.appending(path: "unpressed.html")
        try Data("<!doctype html><script>window.open('https://a.com/')</script>".utf8).write(to: unpressed)
        let site = try web.show(in: files, session: "main")
        let file = try web.show(in: files, session: "main")
        let load = { (id: Int, url: String) in
            files.tell(Channels.WebEngine.load.name, ["id": .number(Double(id)), "url": .string(url)])
            _ = try await files.state(of: id) { state in !loading(state) && state["url"] == .string(url) }
        }
        // Run once the page is pressed, as a script WebKit takes as coming of the press.
        let run = { (id: Int, script: String) in
            let view = web.view(of: id)
            let press = NSEvent.mouseEvent(
                with: .leftMouseDown,
                location: .zero,
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: 1
            )
            if let press { view?.mouseDown(with: press) }
            _ = try? await view?.evaluateJavaScript("void (\(script))")
        }
        let permit = { (question: [JSONName: JSONValue], allow: Bool) in
            files.tell(Channels.WebEngine.permit.name, ["ask": question["ask"] ?? .null, "allow": .bool(allow)])
        }
        try await load(site, server.address + "/page")
        try await load(file, unpressed.absoluteString)

        // When
        try await run(site, "location.href = 'zoommtg://link'")
        let linked = try await files.asked(1)
        permit(linked, true)
        try await Task.sleep(for: .milliseconds(200))
        let openedLink = machine.opened
        try await run(site, "window.open('zoommtg://join')")
        let joined = try await files.asked(2)
        permit(joined, false)
        try await run(site, "window.open('noapp://x')")
        try await run(site, "window.open('about:blank')")
        let handed = try await files.heard(on: Channels.WebEngine.opening, 1)
        try await run(file, "window.open('https://b.com/')")
        try await run(file, "window.open('')")
        let fileOpening = try await files.heard(on: Channels.WebEngine.opening, 2)
        try await Task.sleep(for: .milliseconds(200))

        // Then
        #expect(linked["origin"] == .string(server.address) && linked["app"] == .string("zoom.us"))
        #expect(linked["permissions"] == .array([.string("open:zoommtg")]) && linked["id"] == .number(Double(site)))
        #expect(openedLink == ["zoommtg://link"], "an app allowed opens")
        #expect(joined["url"] == .string("zoommtg://join") && machine.opened == ["zoommtg://link"], "one refused not")
        #expect(files.heard(on: Channels.WebEngine.asking).count == 2, "no app, no question")
        #expect(handed["id"] == .number(Double(site)) && handed["url"] == .string("about:blank"))
        #expect(handed["page"].flatMap { page in page.number.flatMap { id in web.view(of: id) } } != nil)
        #expect(fileOpening["url"] == .string("https://b.com/") && fileOpening["page"] == nil)
        #expect(fileOpening["id"] == .number(Double(file)))
        #expect(files.heard(on: Channels.WebEngine.opening).count == 2, "without a press, or blank of a file, none")
    }

    @Test("a cookie a site sets to last the session lasts 14 days", .timeLimit(.minutes(1)))
    func cookieLifetime() async throws {
        // Given
        let (web, files, _) = try make()
        defer { withExtendedLifetime(web) {} }
        let server = try await Server.start()
        defer { server.stop() }
        let id = try web.show(in: files, session: "main")
        let url = server.address + "/session"

        // When
        files.tell(Channels.WebEngine.load.name, ["id": .number(Double(id)), "url": .string(url)])
        _ = try await files.state(of: id) { state in !loading(state) && state["url"] == .string(url) }
        let cookies = try #require(web.view(of: id)?.configuration.websiteDataStore.httpCookieStore)
        var kept: HTTPCookie?
        for _ in 0..<100 where kept == nil {
            kept = await cookies.allCookies().first { cookie in cookie.name == "s" && !cookie.isSessionOnly }
            try await Task.sleep(for: .milliseconds(20))
        }

        // Then
        let lasts = try #require(kept?.expiresDate).timeIntervalSinceNow
        #expect(abs(lasts - 14 * 24 * 60 * 60) < 60)
    }

    @Test(
        "a site's notification shows once allowed, whole, and hears its click; its clipboard is held to its rights",
        .timeLimit(.minutes(1))
    )
    func siteNotificationsAndClipboard() async throws {
        // Given
        let granted = ["system.site-permissions", "system.clipboard-read", "system.clipboard-write"]
        let (web, files, _) = try make(granted: granted)
        defer { withExtendedLifetime(web) {} }
        let server = try await Server.start()
        defer { server.stop() }
        let id = try web.show(in: files, session: "main")
        let url = server.address + "/page"
        files.tell(Channels.WebEngine.load.name, ["id": .number(Double(id)), "url": .string(url)])
        _ = try await files.state(of: id) { state in !loading(state) && state["url"] == .string(url) }
        let view = try #require(web.view(of: id))
        // Run in the site's own world, as its code.
        let run = { (script: String) async throws -> Any? in
            try await view.callAsyncJavaScript(script, arguments: [:], in: nil, contentWorld: .page)
        }
        // Said as deckit's world says what the site's says.
        let show = { (fields: String) in
            try await view.callAsyncJavaScript(
                "return await window.webkit.messageHandlers.site.postMessage({ op: 'show', \(fields) })",
                arguments: [:],
                in: nil,
                contentWorld: WebTabScript.world
            )
        }
        let title = String(repeating: "x", count: 300)
        let permit = { (question: [JSONName: JSONValue], allow: Bool) in
            files.tell(Channels.WebEngine.permit.name, ["ask": question["ask"] ?? .null, "allow": .bool(allow)])
        }

        // When
        let unallowed = try await show("title: 'Hi', body: 'There', silent: false") as? Bool
        _ = await allow(files, [entry(server.address, "notifications")])
        let permission = try await run("return await Notification.requestPermission()") as? String
        let clicked = Task {
            try await run(
                """
                return await new Promise((done) => {
                    const shown = new Notification('\(title)', { body: 'There', silent: true });
                    shown.onclick = () => done('click');
                    shown.onerror = () => done('error');
                })
                """
            ) as? String
        }
        let notice = try await files.heard(on: Channels.WebEngine.notified, 1)
        files.tell(
            Channels.WebEngine.clickNotification.name,
            ["id": .number(Double(id)), "notification": notice["notification"] ?? .null]
        )
        let misfits = [
            try await show("title: 1, body: '', silent: false"),
            try await show("title: '', body: '', silent: 'no'")
        ]
        machine.text = "copied"
        let read = Task { try await run("return await navigator.clipboard.readText()") as? String }
        let readQuestion = try await files.asked(1)
        permit(readQuestion, true)
        let refused = Task {
            try await run("return await navigator.clipboard.readText().then(() => 'read', (error) => error.name)")
                as? String
        }
        permit(try await files.asked(2), false)
        _ = try await run("await navigator.clipboard.writeText('written')")
        let (click, text, refusal) = (try await clicked.value, try await read.value, try await refused.value)

        // Then
        #expect(unallowed == false && permission == "granted")
        #expect(click == "click", "a notification clicked hears it")
        #expect(notice["title"] == .string(title) && notice["body"] == .string("There"))
        #expect(notice["silent"] == .bool(true))
        #expect(misfits.allSatisfy { misfit in misfit as? Bool == false })
        #expect(files.heard(on: Channels.WebEngine.notified).count == 1)
        #expect(readQuestion["permissions"] == .array([.string("clipboard-read")]))
        #expect(readQuestion["origin"] == .string(server.address))
        #expect(text == "copied" && machine.text == "written")
        #expect(refusal == "NotAllowedError")
    }

    @Test("a site is told the Safari it runs on, and its own world has no way to deckit", .timeLimit(.minutes(1)))
    func siteWorld() async throws {
        // Given
        let (web, files, _) = try make(granted: ["system.site-permissions"])
        defer { withExtendedLifetime(web) {} }
        let server = try await Server.start()
        defer { server.stop() }
        let id = try web.show(in: files, session: "main")
        let url = server.address + "/page"
        files.tell(Channels.WebEngine.load.name, ["id": .number(Double(id)), "url": .string(url)])
        _ = try await files.state(of: id) { state in !loading(state) && state["url"] == .string(url) }
        let view = try #require(web.view(of: id))
        let safari = Bundle(path: "/Applications/Safari.app")?
            .object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String

        // When
        let agent = try await view.evaluateJavaScript("navigator.userAgent", in: nil, contentWorld: .page) as? String
        let webkit = try await view.evaluateJavaScript("typeof window.webkit", in: nil, contentWorld: .page) as? String
        let permission = Task {
            try await view.callAsyncJavaScript(
                "return await Notification.requestPermission()",
                arguments: [:],
                in: nil,
                contentWorld: .page
            ) as? String
        }
        let question = try await files.asked(1)
        files.tell(Channels.WebEngine.permit.name, ["ask": question["ask"] ?? .null, "allow": .bool(false)])

        // Then
        #expect(agent?.hasSuffix(safari.map { safari in "Version/\(safari) Safari/605.1.15" } ?? "Gecko)") == true)
        #expect(webkit == "undefined")
        #expect(question["permissions"] == .array([.string("notifications")]))
        #expect(try await permission.value == "denied", "a site's word reaches deckit through deckit's world")
    }

    @Test(
        "a site takes the screen only with a user activation, asked of the mod, refused on its no",
        .timeLimit(.minutes(1))
    )
    func siteScreen() async throws {
        // Given
        let (web, files, _) = try make(granted: ["system.site-permissions"])
        defer { withExtendedLifetime(web) {} }
        let server = try await Server.start()
        defer { server.stop() }
        let id = try web.show(in: files, session: "main")
        let url = server.address + "/screen"
        files.tell(Channels.WebEngine.load.name, ["id": .number(Double(id)), "url": .string(url)])
        let view = try #require(web.view(of: id))
        let take = "navigator.mediaDevices.getDisplayMedia({ video: true }).then(() => 'taken', (error) => error.name)"

        // When
        let loaded = try await files.state(of: id) { state in
            state["url"] == .string(url) && state["title"] != .string("")
        }
        // WebKit's public way to run a script gives the page a user activation.
        let refused = Task {
            try await view.callAsyncJavaScript("return await \(take)", arguments: [:], in: nil, contentWorld: .page)
                as? String
        }
        let question = try await files.asked(1)
        files.tell(Channels.WebEngine.permit.name, ["ask": question["ask"] ?? .null, "allow": .bool(false)])

        // Then
        #expect(loaded["title"] == .string("InvalidStateError"))
        #expect(question["permissions"] == .array([.string("display-capture")]))
        #expect(try await refused.value == "NotAllowedError")
    }

    @Test(
        "a key a laid web page did not handle goes to the page its element is in, taken where cancelled, else on",
        .timeLimit(.minutes(1))
    )
    func passOn() async throws {
        // Given
        let (web, _, _) = try make()
        let page = ModPage(
            mod: "laying",
            folder: folder,
            store: ModPage.store(key: UUID().uuidString, name: "deckit:test:laying"),
            script: ""
        )
        identity.add(page, mod: PageMod(id: "laying", granted: []))
        let id = try web.show(in: page, session: "main")
        let frame: JSONValue = .object(["x": .number(0), "y": .number(0), "width": .number(80), "height": .number(60)])
        let place: JSONValue = .object(["id": .number(Double(id)), "frame": frame, "visible": .bool(true)])
        web.page(page, told: place, on: "web-place")
        let container = try #require(page.view as? WKWebView)
        let closes = "document.addEventListener('keydown', (event) => {"
            + " if (event.metaKey && event.code === 'KeyW') { event.preventDefault(); document.title = 'closed'; } });"
        _ = try await container.callAsyncJavaScript(closes, arguments: [:], in: nil, contentWorld: .page)
        let tab = try #require(web.view(of: id))
        let key = { (characters: String, code: UInt16) in
            NSEvent.keyEvent(
                with: .keyDown,
                location: .zero,
                modifierFlags: .command,
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                characters: characters,
                charactersIgnoringModifiers: characters,
                isARepeat: false,
                keyCode: code
            )
        }
        let (passed, pass) = AsyncStream<String>.makeStream()
        let otherwise: @MainActor (NSEvent) -> Void = { event in pass.yield(event.charactersIgnoringModifiers ?? "") }

        // When
        let closing = web.passOn(try #require(key("w", 13)), from: tab, otherwise: otherwise)
        while try await container.evaluateJavaScript("document.title") as? String != "closed" {
            try await Task.sleep(for: .milliseconds(20))
        }
        let quitting = web.passOn(try #require(key("q", 12)), from: tab, otherwise: otherwise)
        var heard = passed.makeAsyncIterator()
        let first = await heard.next()
        let apart = web.passOn(try #require(key("w", 13)), from: NSView(), otherwise: otherwise)

        // Then
        #expect(closing && quitting)
        #expect(first == "q")
        #expect(!apart)
        page.close()
    }

    // MARK: - Private
    // The web pages, over a passage two fake mod's pages speak on: `files` granted system.files and `granted`, `plain`
    // nothing.
    private func make(granted: [String] = []) throws -> (WebPages, Embedder, Embedder) {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let passage = Passage(identity: identity, log: Log(folder: folder.appending(path: "logs"), name: "test"))
        let web = WebPages(
            passage: passage,
            identity: identity,
            key: UUID().uuidString,
            id: "test",
            keeping: keeping,
            downloads: folder.appending(path: "downloads"),
            opening: Opening(passage: passage, machine: machine),
            clipboard: machine
        )
        let files = Embedder(listener: passage)
        let plain = Embedder(listener: passage)
        identity.add(files, mod: PageMod(id: "files", granted: ["system.files"] + granted))
        identity.add(plain, mod: PageMod(id: "plain", granted: []))

        return (web, files, plain)
    }

    private func allow(_ page: Embedder, _ entries: [JSONValue]) async -> JSONValue {
        await page.ask(Channels.WebEngine.allow.name, ["name": .string("main"), "entries": .array(entries)])
    }

    private func entry(_ origin: String, _ permission: String) -> JSONValue {
        .object(["origin": .string(origin), "permission": .string(permission)])
    }

    private func write(_ name: String, title: String) throws -> URL {
        let file = folder.appending(path: name)
        try Data("<!doctype html><title>\(title)</title><p>\(title)</p>".utf8).write(to: file)
        return file
    }
}

// What the web engine keeps, in memory.
@MainActor
private final class Keeping: WebKeeping {
    var values: [String: JSONValue] = [:]

    func read(_ key: String) -> JSONValue? {
        values[key]
    }

    func write(_ key: String, _ value: JSONValue) {
        values[key] = value
    }
}

// The machine opening outside the app, which keeps what it was handed instead, and its clipboard's text.
@MainActor
private final class Machine: MachineOpening, MachineClipboard {
    private(set) var opened: [String] = []
    var text = ""

    func readText() -> String {
        text
    }

    func writeText(_ text: String) {
        self.text = text
    }

    func open(web address: String, activates: Bool) async throws {
        opened.append(address)
    }

    func open(file path: String, activates: Bool) async throws {
        opened.append(path)
    }

    func app(for address: String) -> String {
        address.hasPrefix("zoommtg:") ? "zoom.us" : ""
    }

    func open(app address: String) async throws {
        opened.append(address)
    }
}

// A server of the test's own on the machine's loopback, a connection a request: `/set` sets the cookie `a=1`,
// `/session` the cookie `s=1` with no expiry, `/echo` answers the cookies and `x-asked` header it was sent,
// `/redirect` sends to `/echo`, `/large` answers 5 MiB.
private final class Server: @unchecked Sendable {
    // MARK: - Property
    let address: String
    private let listener: NWListener

    // MARK: - Initializer
    private init(listener: NWListener, port: UInt16) {
        self.listener = listener
        self.address = "http://127.0.0.1:\(port)"
    }

    // MARK: - Public
    // A page that takes the screen as it loads, its title what it was answered.
    static let screen = """
        <!doctype html><title></title><script>navigator.mediaDevices.getDisplayMedia({ video: true })
            .then(() => document.title = 'taken', (error) => document.title = error.name)</script>
        """

    static func start() async throws -> Server {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        let listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { connection in
            connection.start(queue: .global())
            answer(connection, Data())
        }
        let port: UInt16 = try await withCheckedThrowingContinuation { continuation in
            listener.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    listener.stateUpdateHandler = nil
                    continuation.resume(returning: listener.port?.rawValue ?? 0)

                case let .failed(error):
                    listener.stateUpdateHandler = nil
                    continuation.resume(throwing: error)

                default:
                    break
                }
            }
            listener.start(queue: .global())
        }

        return Server(listener: listener, port: port)
    }

    func stop() {
        listener.cancel()
    }

    // MARK: - Private
    private static func answer(_ connection: NWConnection, _ read: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, done, _ in
            let read = read + (data ?? Data())
            let text = String(decoding: read, as: UTF8.self)
            guard text.contains("\r\n\r\n") || done else { return answer(connection, read) }
            let lines = text.components(separatedBy: "\r\n")
            let path = lines.first?.split(separator: " ").dropFirst().first.map(String.init) ?? "/"
            let header = { (name: String) in
                lines.first { line in line.lowercased().hasPrefix(name + ":") }
                    .map { line in line.dropFirst(name.count + 1).trimmingCharacters(in: .whitespaces) } ?? ""
            }
            let (head, body): (String, Data) = switch path {
            case "/set": ("200 OK\r\nSet-Cookie: a=1; Path=/; Max-Age=600", Data("set".utf8))
            case "/session": ("200 OK\r\nSet-Cookie: s=1; Path=/", Data("session".utf8))
            case "/redirect": ("302 Found\r\nLocation: /echo", Data())
            case "/large": ("200 OK", Data(count: 5 * 1024 * 1024))
            case "/screen": ("200 OK\r\nContent-Type: text/html", Data(Self.screen.utf8))
            default: ("200 OK", Data("cookie: \(header("cookie")); asked: \(header("x-asked"))".utf8))
            }
            let answer = Data("HTTP/1.1 \(head)\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n".utf8)
            connection.send(content: answer + body, completion: .contentProcessed { _ in connection.cancel() })
        }
    }
}

private func loading(_ state: [JSONName: JSONValue]) -> Bool {
    state["loading"] == .bool(true)
}

// A mod's page that keeps what main tells it; the test speaks for it through its listener.
@MainActor
private final class Embedder: Page {
    // MARK: - Property
    weak var listener: (any PageListener)?
    var isGone = false
    private(set) var told: [JSONValue] = []

    // MARK: - Initializer
    init(listener: any PageListener) {
        self.listener = listener
    }

    // MARK: - Lifecycle
    func load() {}

    func tell(_ message: JSONValue) {
        told.append(message)
    }

    func close() {
        isGone = true
        listener?.page(self, ended: .destroyed)
    }

    // MARK: - Public
    func tell(_ channel: String, _ payload: [JSONName: JSONValue]) {
        listener?.page(self, told: .object(["channel": .string(channel), "payload": .object(payload)]))
    }

    func ask(_ channel: String, _ payload: [JSONName: JSONValue]) async -> JSONValue {
        let message = JSONValue.object(["channel": .string(channel), "payload": .object(payload)])
        return await listener?.page(self, asked: message, sync: false) ?? .null
    }

    // What main told the page on `channel`, in order.
    func heard(on channel: Channel) -> [[JSONName: JSONValue]] {
        told.filter { message in message.channel == channel.name }.map(\.payload)
    }

    // The `count`th question main asked of the page, waited for 10 s at most.
    func asked(_ count: Int) async throws -> [JSONName: JSONValue] {
        try await heard(on: Channels.WebEngine.asking, count)
    }

    // The `count`th message main told the page on `channel` once `holds` holds of it, waited for 10 s at most.
    func heard(
        on channel: Channel,
        _ count: Int,
        _ holds: ([JSONName: JSONValue]) -> Bool = { _ in true }
    ) async throws -> [JSONName: JSONValue] {
        for _ in 0..<500 {
            let heard = heard(on: channel).filter(holds)
            if heard.count >= count { return heard[count - 1] }
            try await Task.sleep(for: .milliseconds(20))
        }
        throw Unheard(channel: channel.name)
    }

    // The state last told of the web page `id` once `holds` holds of it, waited for 10 s at most.
    func state(of id: Int, _ holds: ([JSONName: JSONValue]) -> Bool) async throws -> [JSONName: JSONValue] {
        for _ in 0..<500 {
            let last = told.last { message in
                message.channel == Channels.WebEngine.changed.name && message.payload["id"] == .number(Double(id))
            }
            if let state = last?.payload["state"]?.members, holds(state) { return state }
            try await Task.sleep(for: .milliseconds(20))
        }
        throw Unheard(channel: "\(Channels.WebEngine.changed.name) of \(id)")
    }
}

extension JSONValue {
    fileprivate var members: [JSONName: JSONValue]? {
        if case let .object(members) = self { return members }
        return nil
    }

    fileprivate var items: [JSONValue]? {
        if case let .array(items) = self { return items }
        return nil
    }

    fileprivate var number: Int? {
        if case let .number(number) = self { return Int(number) }
        return nil
    }

    fileprivate var channel: String? {
        if case let .string(name) = members?["channel"] { return name }
        return nil
    }

    fileprivate var payload: [JSONName: JSONValue] {
        members?["payload"]?.members ?? [:]
    }
}
