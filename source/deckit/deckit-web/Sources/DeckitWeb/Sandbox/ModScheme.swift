//
//  ModScheme.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import WebKit

// The scheme `deckit` of a mod's page, as deckit-electron/sandbox serves it: the root is the one page every page of
// deck's is, the rest of the origin the files of the mod's folder, and a POST the page's ask, handed to its page.
@MainActor
final class ModScheme: NSObject, WKURLSchemeHandler {
    // MARK: - Property
    static let name = "deckit"
    // What runs a mod runs in deckit's world, whose code the policy leaves alone; the page's own world runs only
    // scripts from its origin, a mod's own files. What deckit's world loads the policy still holds, so a blob worker is
    // named.
    private static let page = Data(
        """
        <!doctype html>
        <meta charset="utf-8">
        <title></title>
        <meta http-equiv="Content-Security-Policy" content="script-src 'self'; worker-src 'self' blob:; \
        object-src 'none'; base-uri 'none'">

        """.utf8
    )
    // The types of the files a mod's page loads, by extension; any other is sent as bytes.
    private static let types = [
        "html": "text/html; charset=utf-8",
        "js": "text/javascript; charset=utf-8",
        "mjs": "text/javascript; charset=utf-8",
        "css": "text/css; charset=utf-8",
        "json": "application/json",
        "svg": "image/svg+xml",
        "png": "image/png",
        "jpg": "image/jpeg",
        "jpeg": "image/jpeg",
        "gif": "image/gif",
        "webp": "image/webp",
        "ico": "image/x-icon",
        "woff": "font/woff",
        "woff2": "font/woff2",
        "ttf": "font/ttf",
        "otf": "font/otf",
        "txt": "text/plain; charset=utf-8",
        "wasm": "application/wasm",
        "mp3": "audio/mpeg",
        "mp4": "video/mp4"
    ]

    private let folder: URL
    private let asked: @MainActor (Data, @escaping @MainActor (Int, Data) -> Void) -> Void
    private var live: Set<ObjectIdentifier> = []

    // MARK: - Initializer
    // `folder` is the mod's; `asked(body, reply)` hears each POST, answered by `reply(status, body)`.
    init(folder: URL, asked: @escaping @MainActor (Data, @escaping @MainActor (Int, Data) -> Void) -> Void) {
        self.folder = folder.resolvingSymlinksInPath().standardizedFileURL
        self.asked = asked
    }

    // MARK: - Lifecycle
    func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
        let key = ObjectIdentifier(task)
        live.insert(key)
        let answer = { [weak self] (answer: SchemeAnswer) in
            guard let self, live.remove(key) != nil else { return }
            do {
                try answer.answer(task)
            } catch {
                task.didFailWithError(error)
            }
        }
        if task.request.httpMethod == "POST" {
            return asked(task.request.httpBody ?? Data()) { status, body in
                answer(SchemeAnswer(status: status, type: "application/json", body: body))
            }
        }
        let path = task.request.url?.path ?? ""
        if path.isEmpty || path == "/" {
            return answer(SchemeAnswer(type: "text/html; charset=utf-8", body: Self.page))
        }
        guard let file = file(at: path) else { return answer(SchemeAnswer(status: 404)) }
        let type = Self.types[file.pathExtension.lowercased()] ?? "application/octet-stream"
        answer(SchemeAnswer(type: type, file: file))
    }

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {
        live.remove(ObjectIdentifier(task))
    }

    // MARK: - Private
    // The file of the mod's folder a path names: a link out of the folder and a path that is no file are not served.
    private func file(at path: String) -> URL? {
        let file = folder.appendingPathComponent(String(path.drop { $0 == "/" })).resolvingSymlinksInPath()
            .standardizedFileURL
        var isFolder: ObjCBool = false
        guard file.path.hasPrefix(folder.path + "/"),
            FileManager.default.fileExists(atPath: file.path, isDirectory: &isFolder),
            !isFolder.boolValue
        else { return nil }

        return file
    }
}
