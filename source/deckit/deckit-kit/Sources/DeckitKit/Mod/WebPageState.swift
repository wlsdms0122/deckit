//
//  WebPageState.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import Foundation
import Deck
import DeckitWire

// What a web page shows now, as the shell tells it on `web-changed`: its address, title and icon, whether it loads,
// where its history goes, its sound, what it captures, and the load that failed, if one did.
public struct WebPageState: Equatable, Sendable {
    // MARK: - Property
    public static let blankPage = WebPageState()

    public var url = ""
    public var title = ""
    public var icon = ""
    public var isLoading = false
    public var canGoBack = false
    public var canGoForward = false
    public var isBlank = true
    public var isAudible = false
    public var isMuted = false
    public var capture = WebCapture()
    public var failure: WebLoadFailure?

    // MARK: - Initializer
    public init() {}

    // The state the shell tells; a member it leaves out reads as a blank page has it.
    init(_ told: JSONValue?) {
        guard case let .object(members)? = told else { return }
        let text = { (name: JSONName) -> String in
            if case let .string(value)? = members[name] { return value }
            return ""
        }
        let flag = { (name: JSONName) -> Bool in members[name] == .bool(true) }
        url = text("url")
        title = text("title")
        icon = text("icon")
        isLoading = flag("loading")
        canGoBack = flag("canGoBack")
        canGoForward = flag("canGoForward")
        isBlank = members["blank"].map { blank in blank == .bool(true) } ?? true
        isAudible = flag("audible")
        isMuted = flag("muted")
        capture = WebCapture(members["capture"])
        failure = WebLoadFailure(members["failure"])
    }

    // MARK: - Public
    // MARK: - Private
}
