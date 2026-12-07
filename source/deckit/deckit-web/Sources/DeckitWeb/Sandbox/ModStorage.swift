//
//  ModStorage.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import WebKit
import DeckitSystem

// What each mod's pages stored, in the data store their ModPage keeps, named under the app's data `key` and deckit's
// `id`.
@MainActor
public final class ModStorage: PageStorage {
    // MARK: - Property
    private let key: String
    private let id: String

    // MARK: - Initializer
    public init(key: String, id: String) {
        self.key = key
        self.id = id
    }

    // MARK: - Public
    // The data store of `mod`'s pages.
    public func store(of mod: String) -> UUID {
        ModPage.store(key: key, name: "deckit:\(id):\(ModScheme.name)://\(mod).mod")
    }

    // How many items the mod's pages keep in the web's local storage.
    public func count(of mod: String) async throws -> Int {
        guard let count = try await run("return localStorage.length", [:], in: mod) as? Int else {
            throw StorageUnread(mod: mod, reason: "its page answered no count")
        }
        return count
    }

    public func value(of mod: String, key: String) async throws -> String? {
        try await run("return localStorage.getItem(key)", ["key": key], in: mod) as? String
    }

    public func setValue(of mod: String, key: String, text: String?) async throws {
        let script = """
            try {
                if (text === null) localStorage.removeItem(key);
                else localStorage.setItem(key, text);
                return true;
            } catch (error) {
                if (error?.name === 'QuotaExceededError') return false;
                throw error;
            }
            """
        let arguments: [String: Any] = ["key": key, "text": text ?? NSNull()]
        guard try await run(script, arguments, in: mod) as? Bool == true else {
            throw CallError("storage.values.set: no room for \"\(key)\"", kind: "QUOTA_EXCEEDED", stage: "call")
        }
    }

    // What the mod's pages stored, taken with their data store. WebKit holds a store a moment after its last page is
    // let go, so the removal is asked again every 50 ms, 40 times at most.
    public func clear(of mod: String) async throws {
        let store = store(of: mod)
        for attempt in 1... {
            do {
                return try await ModPage.remove(store: store)
            } catch where attempt < 40 {
                try await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    // MARK: - Private
    // What `script` answers, run with `arguments` as a function's body in a blank page of the mod's origin and store
    // that runs nothing, let go once it has answered.
    private func run(_ script: String, _ arguments: [String: Any], in mod: String) async throws -> Any? {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = WKWebsiteDataStore(forIdentifier: store(of: mod))
        configuration.setURLSchemeHandler(BlankScheme(), forURLScheme: ModScheme.name)
        let view = WKWebView(frame: .zero, configuration: configuration)
        let reader = Reader()
        view.navigationDelegate = reader
        defer { view.stopLoading() }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            reader.loaded = { failure in
                if let failure { return continuation.resume(throwing: StorageUnread(mod: mod, reason: failure)) }
                continuation.resume()
            }
            view.load(URLRequest(url: URL(string: "\(ModScheme.name)://\(mod).mod/")!))
        }
        do {
            return try await view.callAsyncJavaScript(script, arguments: arguments, in: nil, contentWorld: .page)
        } catch {
            throw StorageUnread(mod: mod, reason: error.localizedDescription)
        }
    }
}

// A mod's storage that could not be read.
public struct StorageUnread: Error, CustomStringConvertible {
    public let mod: String
    public let reason: String
    public var description: String { "\(mod)'s storage was not read: \(reason)" }
}

// Every address of the scheme answered with a blank page.
@MainActor
private final class BlankScheme: NSObject, WKURLSchemeHandler {
    func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
        try? SchemeAnswer(type: "text/html; charset=utf-8", body: Data()).answer(task)
    }

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {}
}

// The first end of the page's load: `loaded(nil)` once it finished, `loaded(reason)` once it failed or its process
// ended.
@MainActor
private final class Reader: NSObject, WKNavigationDelegate {
    var loaded: ((String?) -> Void)?

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        end(nil)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
        end(error.localizedDescription)
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: any Error
    ) {
        end(error.localizedDescription)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        end("its page is gone")
    }

    private func end(_ reason: String?) {
        let loaded = loaded
        self.loaded = nil
        loaded?(reason)
    }
}
