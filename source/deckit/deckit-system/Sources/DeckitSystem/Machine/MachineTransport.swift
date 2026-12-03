//
//  MachineTransport.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// A local stream socket only the account that runs the app opens, gone as the app quits, a message a line each way.
@MainActor
public protocol MachineTransport: AnyObject {
    // Listens at `path`: each transport connection that arrives is handed to `opened`, which answers what hears it, its
    // line limit `limit` bytes at first. Answers what stops listening; throws why nothing listens.
    func listen(
        at path: String,
        limit: Int,
        opened: @escaping @MainActor (any TransportConnection) -> TransportListener
    ) throws -> () -> Void
}

// A transport connection that arrived: a line longer than its limit closes it.
@MainActor
public protocol TransportConnection: AnyObject {
    func send(_ line: String)
    func limit(_ bytes: Int)
    func close()
}

// What hears a transport connection: each line it sends, and once that it closed, after its last line.
public struct TransportListener {
    public let line: @MainActor (String) -> Void
    public let end: @MainActor () -> Void

    public init(line: @escaping @MainActor (String) -> Void, end: @escaping @MainActor () -> Void) {
        self.line = line
        self.end = end
    }
}
