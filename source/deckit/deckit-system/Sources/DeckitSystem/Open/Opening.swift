//
//  Opening.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import DeckitWire

// Opening outside the app, with the machine: the web in the browser, and a file in its app. What may open a file is
// held to system.file-handlers before it asks (the open channel's guard).
@MainActor
public final class Opening {
    // MARK: - Property
    private static let web: Set<String> = ["http", "https"]

    private let machine: any MachineOpening

    // MARK: - Initializer
    public init(passage: Passage, machine: any MachineOpening) {
        self.machine = machine
        passage.declare([Channels.DeckitOpen.open])
        passage.answer(Channels.DeckitOpen.open) { [weak self] payload, _ in
            try await self?.open(payload["url"]?.text ?? "", activates: payload["activates"] != .bool(false))
            return .null
        }
    }

    // MARK: - Public
    // `url` handed the machine, an address of the web with its scheme and host in lower case and an empty path as
    // `/`, a file's URL as its path, either with `activates`. Refused with UNSUPPORTED_URL for what is no URL, a URL of
    // another scheme, a file on another host than this one or `localhost`, or one whose path does not decode as
    // UTF-8.
    public func open(_ url: String, activates: Bool = true) async throws {
        let unsupported = CallError(
            "\(url) is no address opened outside the app",
            kind: "UNSUPPORTED_URL",
            stage: "call"
        )
        guard var address = URLComponents(string: url), let scheme = address.scheme?.lowercased() else {
            throw unsupported
        }
        address.scheme = scheme
        if Self.web.contains(scheme), address.host?.isEmpty == false {
            address.host = address.host?.lowercased()
            if address.percentEncodedPath.isEmpty { address.percentEncodedPath = "/" }
            guard let web = address.string else { throw unsupported }
            return try await machine.open(web: web, activates: activates)
        }
        // A `%` not before two hexadecimal digits is read as itself by the parse, so it is looked for in what is given.
        guard scheme == "file", ["", "localhost"].contains(address.host ?? ""),
            url.firstMatch(of: /%(?![0-9A-Fa-f]{2})/) == nil,
            let path = address.percentEncodedPath.removingPercentEncoding
        else {
            throw unsupported
        }
        try await machine.open(file: path, activates: activates)
    }

    // MARK: - Private
}
