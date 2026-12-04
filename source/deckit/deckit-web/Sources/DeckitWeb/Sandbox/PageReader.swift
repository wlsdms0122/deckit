//
//  PageReader.swift
//  DeckitWeb
//
//  Created by JSilver on 12/5/26.
//

import WebKit
import Deck

// The reader (deckit-electron/read/reader.js) in a page: the script each document of its main frame starts with in
// deckit's world, the word it posts as it seals a count, `{"reader":{"key","count"}}`, and what is asked of it.
@MainActor
enum PageReader {
    private static let word = #"{"reader":"#

    static func script(_ source: String) -> WKUserScript {
        WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: Messages.world)
    }

    // Whether `text` is the reader's word.
    static func isWord(_ text: String) -> Bool {
        text.hasPrefix(word)
    }

    // The key and the count of the reader's word `text`, nil where it carries none.
    static func heard(_ text: String) -> (key: String, count: Int)? {
        guard case let .object(members)? = try? JSONValue(data: Data(text.utf8)),
            case let .object(word)? = members["reader"],
            case let .string(key)? = word["key"],
            case let .number(count)? = word["count"],
            let whole = Int(exactly: count)
        else { return nil }
        return (key, whole)
    }

    // The value of `globalThis.deckitReader?.<call>` in `web`'s main frame, deckit's world; nil where it is null or
    // the evaluation throws.
    static func ask(_ call: String, of web: WKWebView) async -> JSONValue? {
        let text = await withCheckedContinuation { (continuation: CheckedContinuation<String?, Never>) in
            web.callAsyncJavaScript(
                "return JSON.stringify(globalThis.deckitReader?.\(call) ?? null)",
                arguments: [:],
                in: nil,
                in: Messages.world
            ) { result in
                continuation.resume(returning: try? result.get() as? String)
            }
        }
        guard let text, let answer = try? JSONValue(data: Data(text.utf8)), answer != .null else { return nil }
        return answer
    }
}
