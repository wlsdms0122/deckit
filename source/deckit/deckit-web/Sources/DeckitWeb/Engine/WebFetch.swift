//
//  WebFetch.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import WebKit
import Deck
import DeckitSystem

// A session's request, sent as its pages send one: with the cookies its data store `store` holds and the user agent
// its pages send, the cookies the answers set kept in it. The request is `{ url, method, headers, body, redirect }`,
// `headers` `[[name, value]]`, `body` its bytes in base64 or null, `redirect` `follow`, `error` or `manual`. The answer
// is read as it arrives: one past `limit` bytes is refused QUOTA_EXCEEDED, one not answered REFUSED.
@MainActor
struct WebFetch {
    // MARK: - Property
    private static var userAgent: String?

    private let store: WKWebsiteDataStore
    private let limit: Int

    // MARK: - Initializer
    init(store: WKWebsiteDataStore, limit: Int) {
        self.store = store
        self.limit = limit
    }

    // MARK: - Public
    // `{ url, status, headers, body, redirected }`: the address that answered, after the redirects followed, `headers`
    // `[[name, value]]` by name, and `body` its bytes in base64.
    func answer(_ payload: [JSONName: JSONValue]) async throws -> JSONValue {
        let (request, redirect) = try Self.request(of: payload)
        let configuration = URLSessionConfiguration.ephemeral
        // An answer read through the cache holds headers the cache writes, as an `expires` on a redirect it may keep.
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpAdditionalHeaders = ["User-Agent": await Self.agent()]
        let jar = configuration.httpCookieStorage ?? HTTPCookieStorage()
        let cookies = store.httpCookieStore
        for cookie in await cookies.allCookies() {
            jar.setCookie(cookie)
        }
        let sent = jar.cookies ?? []
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }

        let read = await Reader(redirect: redirect, limit: limit).read(request, in: session)
        await keep(jar.cookies ?? [], over: sent, in: cookies)

        return try Self.value(of: read)
    }

    // MARK: - Private
    // The user agent of a page with WebKit's configuration, as WebKit makes it.
    private static func agent() async -> String {
        if let userAgent { return userAgent }
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let view = WKWebView(frame: .zero, configuration: configuration)
        let agent = (try? await view.evaluateJavaScript("navigator.userAgent")) as? String ?? ""
        userAgent = agent

        return agent
    }

    private static func request(of payload: [JSONName: JSONValue]) throws -> (URLRequest, Reader.Redirect) {
        guard case let .string(address) = payload["url"], let url = URL(string: address) else {
            throw invalid("a request has no address")
        }
        guard case let .string(name) = payload["redirect"], let redirect = Reader.Redirect(rawValue: name) else {
            throw invalid("a redirect is follow, error or manual")
        }
        var request = URLRequest(url: url)
        if case let .string(method) = payload["method"] { request.httpMethod = method }
        if case let .array(headers) = payload["headers"] {
            for header in headers {
                guard case let .array(pair) = header, pair.count == 2, case let .string(name) = pair[0],
                    case let .string(value) = pair[1]
                else {
                    throw invalid("a header is [name, value]")
                }
                request.addValue(value, forHTTPHeaderField: name)
            }
        }
        if case let .string(body) = payload["body"] {
            guard let bytes = Data(base64Encoded: body) else { throw invalid("a request's body is not base64") }
            request.httpBody = bytes
        }

        return (request, redirect)
    }

    private static func value(of read: Reader.Read) throws -> JSONValue {
        if let failure = read.failure { throw failure }
        guard let response = read.response as? HTTPURLResponse, let url = response.url else {
            throw CallError("not answered over HTTP", kind: "REFUSED", stage: "call")
        }
        // The response's fields hold one value a name, a name it repeats joined by ", ".
        let headers = response.allHeaderFields
            .compactMap { name, value -> (String, String)? in
                guard let name = name as? String else { return nil }
                return (name.lowercased(), "\(value)")
            }
            .sorted { one, other in one.0 < other.0 }

        return .object([
            "url": .string(url.absoluteString),
            "status": .number(Double(response.statusCode)),
            "headers": .array(headers.map { name, value in .array([.string(name), .string(value)]) }),
            "body": .string(read.body.base64EncodedString()),
            "redirected": .bool(read.redirected)
        ])
    }

    private static func invalid(_ problem: String) -> CallError {
        CallError("web.session.fetch: \(problem)", kind: "INVALID_ARGUMENT", stage: "call")
    }

    // What the answers set, changed or removed of the cookies `sent`, done in the store too.
    private func keep(_ answered: [HTTPCookie], over sent: [HTTPCookie], in store: WKHTTPCookieStore) async {
        let before = Dictionary(sent.map { cookie in (Self.key(of: cookie), cookie) }) { _, last in last }
        let after = Set(answered.map(Self.key(of:)))
        for cookie in answered {
            let was = before[Self.key(of: cookie)]
            if let was, was.value == cookie.value, was.expiresDate == cookie.expiresDate { continue }
            await store.setCookie(cookie)
        }
        for cookie in sent where !after.contains(Self.key(of: cookie)) {
            await store.deleteCookie(cookie)
        }
    }

    private static func key(of cookie: HTTPCookie) -> String {
        "\(cookie.domain)\t\(cookie.path)\t\(cookie.name)"
    }
}

// A request's answer read as it arrives, a block of bytes at a time, and stopped past `limit` bytes. A redirect is
// followed for `follow`; for `manual` the redirect is the answer, and for `error` it is refused.
private final class Reader: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    enum Redirect: String {
        case follow
        case error
        case manual
    }

    struct Read {
        let body: Data
        let response: URLResponse?
        let redirected: Bool
        let failure: CallError?
    }

    // MARK: - Property
    private let redirect: Redirect
    private let limit: Int
    private let lock = NSLock()
    private var body = Data()
    private var response: URLResponse?
    private var redirected = false
    private var failure: CallError?
    private var continuation: CheckedContinuation<Read, Never>?

    // MARK: - Initializer
    init(redirect: Redirect, limit: Int) {
        self.redirect = redirect
        self.limit = limit
    }

    // MARK: - Lifecycle
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? {
        lock.withLock {
            switch redirect {
            case .follow:
                redirected = true
                return request

            case .error:
                failure = CallError("redirected, and the request's redirect is error", kind: "REFUSED", stage: "call")
                return nil

            case .manual:
                return nil
            }
        }
    }

    func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive response: URLResponse
    ) async -> URLSession.ResponseDisposition {
        lock.withLock {
            self.response = response
            guard response.expectedContentLength > limit else { return .allow }
            failure = tooLarge(Int(response.expectedContentLength))

            return .cancel
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        let over = lock.withLock {
            body.append(data)
            guard body.count > limit else { return false }
            failure = tooLarge(body.count)

            return true
        }
        if over { dataTask.cancel() }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let (continuation, outcome) = lock.withLock {
            let continuation = self.continuation
            self.continuation = nil
            if failure == nil, let error {
                failure = CallError(error.localizedDescription, kind: "REFUSED", stage: "call")
            }

            return (continuation, Read(body: body, response: response, redirected: redirected, failure: failure))
        }
        continuation?.resume(returning: outcome)
    }

    // MARK: - Public
    func read(_ request: URLRequest, in session: URLSession) async -> Read {
        await withCheckedContinuation { continuation in
            lock.withLock { self.continuation = continuation }
            let task = session.dataTask(with: request)
            task.delegate = self
            task.resume()
        }
    }

    // MARK: - Private
    private func tooLarge(_ bytes: Int) -> CallError {
        CallError("response too large: more than \(limit) bytes (\(bytes))", kind: "QUOTA_EXCEEDED", stage: "call")
    }
}
