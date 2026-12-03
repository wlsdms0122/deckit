//
//  SchemeAnswer.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import WebKit

// What answers a load of a page's own scheme: `status` and `type` over the bytes of `body`, or of the file at `file`.
// A file answered 200 answers the one range of its bytes a request asks for, as media loads do.
struct SchemeAnswer {
    // MARK: - Property
    let status: Int
    let type: String
    let body: Data
    let file: URL?

    // MARK: - Initializer
    init(status: Int = 200, type: String = "text/plain", body: Data = Data(), file: URL? = nil) {
        self.status = status
        self.type = type
        self.body = body
        self.file = file
    }

    // MARK: - Public
    // The answer to `task`, its response and bytes, finished. Throws where the file cannot be read.
    func answer(_ task: any WKURLSchemeTask) throws {
        guard let url = task.request.url else { throw URLError(.badURL) }
        var data = try file.map { try Data(contentsOf: $0, options: .alwaysMapped) } ?? body
        var status = status
        var headers = ["Content-Type": type]
        if file != nil {
            headers["Accept-Ranges"] = "bytes"
            if status == 200,
                let asked = task.request.value(forHTTPHeaderField: "Range"),
                let bytes = Self.bytes(asked, of: data.count)
            {
                headers["Content-Range"] = "bytes \(bytes.lowerBound)-\(bytes.upperBound - 1)/\(data.count)"
                data = data.subdata(in: bytes)
                status = 206
            }
        }
        headers["Content-Length"] = "\(data.count)"
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)
        guard let response else { throw URLError(.badServerResponse) }
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    // MARK: - Private
    // The bytes of `count` a Range header asks for, one range of them (`bytes=a-b`, `bytes=a-` or `bytes=-n`), or nil
    // for one it does not ask so or that is past the end: the whole is answered then.
    private static func bytes(_ header: String, of count: Int) -> Range<Int>? {
        guard header.hasPrefix("bytes="), !header.contains(",") else { return nil }
        let ends = header.dropFirst("bytes=".count).split(separator: "-", omittingEmptySubsequences: false)
        guard ends.count == 2 else { return nil }
        let (first, last) = (Int(ends[0]), Int(ends[1]))
        switch (first, last) {
        case let (start?, end?) where start <= end && start < count:
            return start..<min(end + 1, count)

        case let (start?, nil) where ends[1].isEmpty && start < count:
            return start..<count

        case let (nil, suffix?) where ends[0].isEmpty && suffix > 0 && count > 0:
            return max(count - suffix, 0)..<count

        default:
            return nil
        }
    }
}
