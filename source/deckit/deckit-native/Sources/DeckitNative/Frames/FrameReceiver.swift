//
//  FrameReceiver.swift
//  DeckitNative
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import os
import DeckitMach
import DeckitWire

// The receive right of a `frames` carrier, checked in under its name, and the thread that waits on it: each note, the
// port it carried and its sender's pid go to what `start` is handed, on the main queue, in the order they came. Once
// ended, the thread destroys the right, and the name with it.
final class FrameReceiver: Sendable {
    // MARK: - Property
    let name: String
    private let port: mach_port_t
    private let ended = OSAllocatedUnfairLock(initialState: false)

    // MARK: - Initializer
    // Nil where the name does not check in.
    init?(name: String) {
        var port = mach_port_t(MACH_PORT_NULL)
        guard deckit_mach_check_in(name, &port) == KERN_SUCCESS else { return nil }
        self.name = name
        self.port = port
    }

    // MARK: - Public
    func start(_ received: @escaping @MainActor @Sendable (FrameNote, mach_port_t, pid_t) -> Void) {
        let (port, ended) = (port, ended)
        Thread.detachNewThread {
            Self.listen(port, ended: ended, received: received)
        }
    }

    func end() {
        ended.withLock { $0 = true }
    }

    // MARK: - Private
    private static func listen(
        _ port: mach_port_t,
        ended: OSAllocatedUnfairLock<Bool>,
        received: @escaping @MainActor @Sendable (FrameNote, mach_port_t, pid_t) -> Void
    ) {
        while !ended.withLock({ $0 }) {
            var carried = mach_port_t(MACH_PORT_NULL)
            var words = [UInt64](repeating: 0, count: 8)
            var sender: pid_t = 0
            let result = words.withUnsafeMutableBufferPointer { words in
                deckit_mach_receive(port, 250, &carried, words.baseAddress, &sender)
            }
            if result == MACH_RCV_TIMED_OUT || result == MACH_RCV_INVALID_DATA || result == MACH_RCV_TOO_LARGE {
                continue
            }
            guard result == KERN_SUCCESS else { break }
            guard let note = FrameNote(words: words) else {
                deckit_mach_release(carried)
                continue
            }
            let (port, pid) = (carried, sender)
            DispatchQueue.main.async { MainActor.assumeIsolated { received(note, port, pid) } }
        }
        deckit_mach_end(port)
    }
}
