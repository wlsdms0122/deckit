//
//  ModStorage+Write.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
import WebKit
@testable import DeckitWeb

extension ModStorage {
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
