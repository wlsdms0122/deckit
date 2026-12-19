//
//  WebCertificate.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import Foundation
import Deck
import DeckitWire

// A certificate the shell refused for a page, as `web-certificate-refused` tells it: the address and host it was
// shown for, why it was refused, and whose it is.
public struct WebCertificate: Equatable, Sendable {
    // MARK: - Property
    public let url: String
    public let host: String
    public let error: String
    public let fingerprint: String
    public let subject: String
    public let issuer: String

    // MARK: - Initializer
    public init(url: String, host: String, error: String, fingerprint: String, subject: String, issuer: String) {
        self.url = url
        self.host = host
        self.error = error
        self.fingerprint = fingerprint
        self.subject = subject
        self.issuer = issuer
    }

    // `{ url, host, error, fingerprint, subject, issuer }`, a member left out read as ""; nil for no object.
    init?(_ told: JSONValue?) {
        guard case let .object(members)? = told else { return nil }
        let text = { (name: JSONName) -> String in
            if case let .string(value)? = members[name] { return value }
            return ""
        }
        self.init(
            url: text("url"),
            host: text("host"),
            error: text("error"),
            fingerprint: text("fingerprint"),
            subject: text("subject"),
            issuer: text("issuer")
        )
    }

    // MARK: - Public
    // MARK: - Private
}
