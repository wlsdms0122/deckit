//
//  Function.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// A function that crosses a connection. One the mod makes runs in its own process as the other end calls it; one it
// receives calls the end that handed it over, and is let go there by `deinit`. One received is never handed on.
public final class Function: Sendable, Equatable {
    // MARK: - Property
    private let body: @Sendable ([Value]) async throws -> Value
    private let released: (@Sendable () -> Void)?

    // Whether it calls another end.
    var isReference: Bool { released != nil }

    // MARK: - Initializer
    public init(_ body: @escaping @Sendable ([Value]) async throws -> Value) {
        self.body = body
        self.released = nil
    }

    init(reference body: @escaping @Sendable ([Value]) async throws -> Value, released: @escaping @Sendable () -> Void) {
        self.body = body
        self.released = released
    }

    deinit {
        released?()
    }

    // MARK: - Public
    public func callAsFunction(_ args: Value...) async throws -> Value {
        try await body(args)
    }

    public func call(_ args: [Value]) async throws -> Value {
        try await body(args)
    }

    public static func == (lhs: Function, rhs: Function) -> Bool {
        lhs === rhs
    }
}
