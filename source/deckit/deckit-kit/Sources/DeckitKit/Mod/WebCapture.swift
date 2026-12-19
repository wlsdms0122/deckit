//
//  WebCapture.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import Foundation
import Deck
import DeckitWire

// What a page captures now, as the shell tells it in a page's state.
public struct WebCapture: Equatable, Sendable {
    // MARK: - Property
    public var capturesCamera = false
    public var capturesMicrophone = false
    public var capturesScreen = false

    // MARK: - Initializer
    public init() {}

    // `{ camera, microphone, screen }`, a member left out read as not captured.
    init(_ told: JSONValue?) {
        guard case let .object(members)? = told else { return }
        capturesCamera = members["camera"] == .bool(true)
        capturesMicrophone = members["microphone"] == .bool(true)
        capturesScreen = members["screen"] == .bool(true)
    }

    // MARK: - Public
    // MARK: - Private
}
