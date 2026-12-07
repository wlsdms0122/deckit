//
//  NativeProcess.swift
//  DeckitNative
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import os
import Deck
import DeckitWire

// A principal's process: an executable spawned in a process group of its own, connected to the app by a pair of
// sockets. The child's end is its descriptor 3, named by `DECKIT_CHANNEL=3`; its stdout and stderr go to `log` a line
// each under `name`. The app's end is read on a thread of its own, each envelope handed to `heard`, and the end of its
// stream told once to `ended`: the child's end closing, the app's closing, or a line that is not an envelope. What is
// sent is written in order off the caller's thread. The process is reaped when it ends.
public final class NativeProcess: Sendable {
    // MARK: - Property
    // The child's descriptor of the app's connection.
    public static let channel: Int32 = 3

    // A write to an end that is gone fails instead of ending the app.
    private static let pipeIgnored: Void = {
        signal(SIGPIPE, SIG_IGN)
    }()

    // The process's id, which is its group's too.
    public let id: pid_t

    private let socket: Int32
    private let writing: DispatchQueue
    // The wait status once reaped, or who waits for it.
    private let status = OSAllocatedUnfairLock<(Int32?, [CheckedContinuation<Int32, Never>])>(initialState: (nil, []))

    // MARK: - Initializer
    public init(
        executable: String,
        arguments: [String] = [],
        environment: [String: String],
        name: String,
        limit: Int,
        log: @escaping @Sendable (_ name: String, _ line: String) -> Void,
        heard: @escaping @Sendable (Envelope) -> Void,
        ended: @escaping @Sendable () -> Void
    ) throws {
        _ = Self.pipeIgnored
        let pair = try socketPair()
        var on: Int32 = 1
        setsockopt(pair.app, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        let out: (read: Int32, write: Int32)
        let err: (read: Int32, write: Int32)
        do {
            out = try pipePair()
            err = try pipePair()
        } catch {
            closeDescriptor(pair.app)
            closeDescriptor(pair.child)
            throw error
        }
        defer {
            closeDescriptor(pair.child)
            closeDescriptor(out.write)
            closeDescriptor(err.write)
        }
        do {
            id = try spawn(
                executable,
                arguments: arguments,
                environment: environment.merging(["DECKIT_CHANNEL": "\(Self.channel)"]) { _, channel in channel },
                descriptors: [out.write: 1, err.write: 2, pair.child: Self.channel]
            )
        } catch {
            for descriptor in [pair.app, out.read, err.read] { closeDescriptor(descriptor) }
            throw error
        }
        socket = pair.app
        writing = DispatchQueue(label: "deckit.native.\(name).writing")

        Self.thread("deckit.native.\(name).out") { lines(of: out.read) { line in log(name, line) } }
        Self.thread("deckit.native.\(name).err") { lines(of: err.read) { line in log(name, line) } }
        Self.thread("deckit.native.\(name).channel") { [self] in
            readChannel(limit: limit, heard: heard)
            ended()
        }
        Self.thread("deckit.native.\(name).wait") { [self] in reap() }
    }

    deinit {
        closeDescriptor(socket)
    }

    // MARK: - Public
    // Sends `envelope`; a write that fails ends the stream.
    public func send(_ envelope: Envelope) throws {
        let line = try envelope.line()
        writing.async { [self] in
            guard writeAll(socket, line) else { return close() }
        }
    }

    // Closes the app's end: the child reads the end of its stream, and the app's reading ends.
    public func close() {
        shutdown(socket, SHUT_RDWR)
    }

    // Asks the process's group to end with `SIGTERM`, and ends it with `SIGKILL` after `grace`.
    public func end(grace: Duration) {
        kill(-id, SIGTERM)
        let (seconds, attoseconds) = grace.components
        let nanoseconds = Int(seconds) * 1_000_000_000 + Int(attoseconds / 1_000_000_000)
        DispatchQueue.global().asyncAfter(deadline: .now() + .nanoseconds(nanoseconds)) { [id] in
            kill(-id, SIGKILL)
        }
    }

    // The process's wait status, once it has ended and been reaped.
    public func exited() async -> Int32 {
        await withCheckedContinuation { continuation in
            let reaped = status.withLock { status -> Int32? in
                if status.0 == nil { status.1.append(continuation) }
                return status.0
            }
            if let reaped { continuation.resume(returning: reaped) }
        }
    }

    // MARK: - Private
    private func readChannel(limit: Int, heard: (Envelope) -> Void) {
        var reader = LineReader(limit: limit)
        var buffer = [UInt8](repeating: 0, count: 65536)
        while true {
            let count = readBytes(socket, &buffer)
            if count < 0, errno == EINTR { continue }
            guard count > 0 else { return }
            do {
                for line in try reader.take(buffer[..<count]) { heard(try Envelope(line: line)) }
            } catch {
                return close()
            }
        }
    }

    private func reap() {
        var reaped: Int32 = 0
        while waitpid(id, &reaped, 0) < 0, errno == EINTR {}
        let waiting = status.withLock { [reaped] status in
            status.0 = reaped
            defer { status.1 = [] }
            return status.1
        }
        for continuation in waiting { continuation.resume(returning: reaped) }
    }

    private static func thread(_ name: String, _ body: @escaping @Sendable () -> Void) {
        let thread = Thread(block: body)
        thread.name = name
        thread.start()
    }
}

// Each line read from `descriptor` until its end, what follows the last line end too, and then closes it. A line is
// handed in pieces of at most 64 KiB.
private func lines(of descriptor: Int32, _ line: (String) -> Void) {
    var rest: [UInt8] = []
    var buffer = [UInt8](repeating: 0, count: 65536)
    while true {
        let count = readBytes(descriptor, &buffer)
        if count < 0, errno == EINTR { continue }
        guard count > 0 else { break }
        rest.append(contentsOf: buffer[..<count])
        while let end = rest.firstIndex(of: 0x0A) {
            line(String(decoding: rest[..<end], as: UTF8.self))
            rest.removeFirst(end + 1)
        }
        while rest.count > buffer.count {
            line(String(decoding: rest[..<buffer.count], as: UTF8.self))
            rest.removeFirst(buffer.count)
        }
    }
    if !rest.isEmpty { line(String(decoding: rest, as: UTF8.self)) }
    closeDescriptor(descriptor)
}
