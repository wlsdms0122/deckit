//
//  SocketTransport.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import CryptoKit
import os

// The machine's transport as a local stream socket at a path, a message a line each way, which only the account that
// runs the app can open: a file left there by a run that did not end well is removed first, and the file goes as the
// app ends. Where the path is longer than a socket's may be, the socket is bound at a short path in the temporary
// folder and the path is a link to it, there while it listens: whoever connects follows the link.
@MainActor
public final class SocketTransport: MachineTransport {
    // MARK: - Property
    // The files of every socket listening, removed as the app ends.
    fileprivate nonisolated static let listening = OSAllocatedUnfairLock<Set<String>>(initialState: [])
    private nonisolated static let removedAtExit: Void = {
        atexit {
            for file in SocketTransport.listening.withLock({ files in files }) { unlink(file) }
        }
    }()

    // Each socket listening, kept until it stops.
    private var listeners: [ObjectIdentifier: SocketListener] = [:]

    // MARK: - Initializer
    public init() {}

    // MARK: - Public
    public func listen(
        at path: String,
        limit: Int,
        opened: @escaping @MainActor (any TransportConnection) -> TransportListener
    ) throws -> () -> Void {
        _ = Self.removedAtExit
        let listener = try SocketListener(path: path, limit: limit, opened: opened)
        let key = ObjectIdentifier(listener)
        listeners[key] = listener
        return { [weak self] in
            MainActor.assumeIsolated {
                self?.listeners[key] = nil
                listener.stop()
            }
        }
    }

    // MARK: - Private
}

// The longest path a local socket is bound at, in bytes: the system refuses a longer one.
private let longest = MemoryLayout.size(ofValue: sockaddr_un().sun_path) - 1

// A socket listening at a path, and the transport connections that arrived on it.
@MainActor
private final class SocketListener {
    // MARK: - Property
    private let files: Set<String>
    private let source: any DispatchSourceRead
    private var connections: [ObjectIdentifier: SocketConnection] = [:]

    // MARK: - Initializer
    init(
        path: String,
        limit: Int,
        opened: @escaping @MainActor (any TransportConnection) -> TransportListener
    ) throws {
        let place = placeOf(path)
        guard place.utf8.count <= longest else { throw POSIXError(.ENAMETOOLONG) }
        unlink(path)
        unlink(place)
        let server = try listening(at: place)
        if place != path, symlink(place, path) != 0 {
            let failure = lastFailure()
            closeDescriptor(server)
            unlink(place)
            throw failure
        }
        files = [path, place]
        SocketTransport.listening.withLock { [files] listening in listening.formUnion(files) }
        source = DispatchSource.makeReadSource(fileDescriptor: server, queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.take(server: server, limit: limit, opened: opened) }
        }
        source.setCancelHandler { closeDescriptor(server) }
        source.resume()
    }

    // MARK: - Public
    func stop() {
        source.cancel()
        for connection in connections.values { connection.close() }
        for file in files { unlink(file) }
        SocketTransport.listening.withLock { [files] listening in listening.subtract(files) }
    }

    // MARK: - Private
    private func take(
        server: Int32,
        limit: Int,
        opened: @MainActor (any TransportConnection) -> TransportListener
    ) {
        while true {
            let descriptor = accept(server, nil, nil)
            guard descriptor >= 0 else { return }
            let connection = SocketConnection(descriptor: descriptor, limit: limit) { [weak self] connection in
                self?.connections[ObjectIdentifier(connection)] = nil
            }
            connections[ObjectIdentifier(connection)] = connection
            connection.start(opened(connection))
        }
    }
}

// A transport connection that arrived on the socket: lines read as they come, each up to its limit, and what is sent
// written as the other end takes it.
@MainActor
private final class SocketConnection: TransportConnection {
    // MARK: - Property
    private let descriptor: Int32
    private var bound: Int
    private let gone: @MainActor (SocketConnection) -> Void
    private var listener: TransportListener?
    private var reading: (any DispatchSourceRead)?
    private var writing: (any DispatchSourceWrite)?
    private var rest = Data()
    private var unsent = Data()
    private var ended = false
    private var endHeard = false

    // MARK: - Initializer
    init(descriptor: Int32, limit: Int, gone: @escaping @MainActor (SocketConnection) -> Void) {
        self.descriptor = descriptor
        self.bound = limit
        self.gone = gone
        var on: Int32 = 1
        setsockopt(descriptor, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        _ = fcntl(descriptor, F_SETFL, O_NONBLOCK)
    }

    // MARK: - Public
    // Hears the connection through `listener`, which hears its end once, even where it ended before.
    func start(_ listener: TransportListener) {
        self.listener = listener
        guard !ended else { return heardEnd() }
        let reading = DispatchSource.makeReadSource(fileDescriptor: descriptor, queue: .main)
        reading.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.readLines() } }
        reading.setCancelHandler { [descriptor] in closeDescriptor(descriptor) }
        self.reading = reading
        reading.resume()
    }

    func send(_ line: String) {
        guard !ended else { return }
        unsent.append(contentsOf: Array(line.utf8) + [0x0A])
        writeUnsent()
    }

    func limit(_ bytes: Int) {
        bound = bytes
    }

    func close() {
        end()
    }

    // MARK: - Private
    private func readLines() {
        var buffer = [UInt8](repeating: 0, count: 65536)
        while !ended {
            let count = read(descriptor, &buffer, buffer.count)
            guard count > 0 else {
                if count < 0, errno == EAGAIN { return }
                return end()
            }
            rest.append(contentsOf: buffer[..<count])
            while !ended, let index = rest.firstIndex(of: 0x0A) {
                let line = rest[rest.startIndex..<index]
                rest = Data(rest[rest.index(after: index)...])
                guard line.count <= bound else { return end() }
                if !line.isEmpty { listener?.line(String(decoding: line, as: UTF8.self)) }
            }
            if rest.count > bound { return end() }
        }
    }

    private func writeUnsent() {
        while !ended, !unsent.isEmpty {
            let count = unsent.withUnsafeBytes { bytes in write(descriptor, bytes.baseAddress, bytes.count) }
            guard count > 0 else {
                guard count < 0, errno == EAGAIN else { return end() }
                return writeWhenWritable()
            }
            unsent.removeFirst(count)
        }
        writing?.cancel()
        writing = nil
    }

    private func writeWhenWritable() {
        guard writing == nil else { return }
        let writing = DispatchSource.makeWriteSource(fileDescriptor: descriptor, queue: .main)
        writing.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.writeUnsent() } }
        self.writing = writing
        writing.resume()
    }

    private func end() {
        guard !ended else { return }
        ended = true
        writing?.cancel()
        writing = nil
        if let reading {
            reading.cancel()
        } else {
            closeDescriptor(descriptor)
        }
        reading = nil
        heardEnd()
    }

    private func heardEnd() {
        guard let listener, !endHeard else { return }
        endHeard = true
        gone(self)
        listener.end()
    }
}

// Where the socket at `path` is bound: at `path`, or where that is too long for one, at a name made of it in the
// temporary folder.
private func placeOf(_ path: String) -> String {
    guard path.utf8.count > longest else { return path }
    let hash = SHA256.hash(data: Data(path.utf8)).map { byte in String(format: "%02x", byte) }.joined().prefix(16)
    return FileManager.default.temporaryDirectory.appending(path: "deckit-\(hash).sock").path(percentEncoded: false)
}

// A socket listening at `place`, not blocking. The file is made for its owner alone, never open to another account
// for a moment.
private func listening(at place: String) throws -> Int32 {
    let server = socket(AF_UNIX, SOCK_STREAM, 0)
    guard server >= 0 else { throw lastFailure() }
    var address = sockaddr_un()
    address.sun_family = sa_family_t(AF_UNIX)
    withUnsafeMutableBytes(of: &address.sun_path) { bytes in bytes.copyBytes(from: place.utf8) }
    let mask = umask(0o177)
    let bound = withUnsafePointer(to: &address) { pointer in
        pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { address in
            bind(server, address, socklen_t(MemoryLayout<sockaddr_un>.size))
        }
    }
    _ = umask(mask)
    guard bound == 0, listen(server, SOMAXCONN) == 0, fcntl(server, F_SETFL, O_NONBLOCK) == 0 else {
        let failure = lastFailure()
        closeDescriptor(server)
        unlink(place)
        throw failure
    }
    return server
}

private func closeDescriptor(_ descriptor: Int32) {
    close(descriptor)
}

private func lastFailure() -> POSIXError {
    POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
}
