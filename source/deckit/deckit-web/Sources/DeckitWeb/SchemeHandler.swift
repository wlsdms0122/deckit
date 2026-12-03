//
//  SchemeHandler.swift
//  DeckitWeb
//
//  Created by JSilver on 11/1/26.
//

import Foundation
import WebKit
import CNodeAPI

// A scheme of the page's own, each load of it answered by JavaScript, at once or later: `request` ({ url, method, body,
// reply }), and `reply({ status, type, body, file })`, the text of `body` or the bytes of the file at the path `file`,
// `status` 200 and `type` text/plain where it says none. A file answered 200 answers the one range of its bytes a
// request asks for, as media loads do. A page waiting on a synchronous request waits until the reply.
@MainActor
final class SchemeHandler: NSObject, WKURLSchemeHandler {
    // MARK: - Property
    private let emitter: Emitter
    private var live: Set<ObjectIdentifier> = []

    // MARK: - Initializer
    init(emitter: Emitter) {
        self.emitter = emitter
    }

    // MARK: - Lifecycle
    func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
        guard let url = task.request.url else {
            task.didFailWithError(URLError(.badURL))
            return
        }

        let key = ObjectIdentifier(task)
        live.insert(key)
        let reply = Reply { [weak self] node, arguments in
            guard let self, live.remove(key) != nil else { return }
            do {
                let member = { (name: String) throws -> napi_value? in
                    try arguments.first.flatMap { try node.member($0, name) }
                }
                try SchemeAnswer(
                    status: try member("status").map { try node.integer($0) } ?? 200,
                    type: try member("type").map { try node.string($0) } ?? "text/plain",
                    body: Data((try member("body").map { try node.string($0) } ?? "").utf8),
                    file: try member("file").map { URL(fileURLWithPath: try node.string($0)) }
                ).answer(task)
            } catch {
                // A reply that cannot be made fails the load, so nothing waits on it.
                task.didFailWithError(error)
                throw error
            }
        }
        emitter.emit("request", [
            "url": url.absoluteString,
            "method": task.request.httpMethod ?? "GET",
            "body": task.request.httpBody.flatMap { String(data: $0, encoding: .utf8) },
            "reply": reply
        ])
    }

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {
        live.remove(ObjectIdentifier(task))
    }

    // MARK: - Private
}
