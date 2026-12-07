//
//  ModStorageTests.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
import WebKit
@testable import DeckitWeb

// A mod's storage counted, written by a page of its store, erased, under a key of the test's own, in pages never shown.
@MainActor
@Suite(.serialized)
struct ModStorageTests {
    // MARK: - Test
    @Test(.timeLimit(.minutes(1)))
    func aModsStorageIsCountedAndErased() async throws {
        let storage = ModStorage(key: UUID().uuidString, id: "test")
        #expect(try await storage.count(of: "m") == 0)

        try await storage.write(["a", "b"], of: "m")
        #expect(try await storage.count(of: "m") == 2)
        #expect(try await storage.count(of: "n") == 0)

        try await storage.clear(of: "m")
        #expect(try await storage.count(of: "m") == 0)
        try await storage.clear(of: "m")
        try await storage.clear(of: "n")
        try await storage.clear(of: "never-made")
    }

    @Test
    func aModsStoreIsNamedAsAModPagesIs() {
        #expect(
            ModStorage(key: "key", id: "id").store(of: "mod")
                == ModPage.store(key: "key", name: "deckit:id:deckit://mod.mod")
        )
    }
}

private extension ModStorage {
    // `keys` set in the local storage of a page of `mod`'s origin and store.
    func write(_ keys: [String], of mod: String) async throws {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = WKWebsiteDataStore(forIdentifier: store(of: mod))
        configuration.setURLSchemeHandler(Blank(), forURLScheme: ModScheme.name)
        let view = WKWebView(frame: .zero, configuration: configuration)
        let loaded = Loaded()
        view.navigationDelegate = loaded
        view.load(URLRequest(url: URL(string: "deckit://\(mod).mod/")!))
        while !loaded.done { try await Task.sleep(for: .milliseconds(20)) }
        let script = keys.map { "localStorage.setItem('\($0)', '1');" }.joined()
        _ = try await view.callAsyncJavaScript(script, contentWorld: .page)
    }
}

@MainActor
private final class Blank: NSObject, WKURLSchemeHandler {
    func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
        try? SchemeAnswer(type: "text/html; charset=utf-8").answer(task)
    }

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {}
}

@MainActor
private final class Loaded: NSObject, WKNavigationDelegate {
    private(set) var done = false

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        done = true
    }
}
