//
//  Spawn.swift
//  DeckitNative
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// The lowest descriptor a spawn's own descriptors are moved to, above every one a child is given.
private let above: Int32 = 10

// A connected pair of local stream sockets, the app's end and the child's, each closed in any program executed.
func socketPair() throws -> (app: Int32, child: Int32) {
    var pair: [Int32] = [-1, -1]
    guard socketpair(AF_UNIX, SOCK_STREAM, 0, &pair) == 0 else { throw lastFailure() }
    return (try raised(pair[0]), try raised(pair[1]))
}

// A pipe, each end closed in any program executed.
func pipePair() throws -> (read: Int32, write: Int32) {
    var pair: [Int32] = [-1, -1]
    guard pipe(&pair) == 0 else { throw lastFailure() }
    return (try raised(pair[0]), try raised(pair[1]))
}

// Spawns `executable` with `arguments` and `environment` alone, in a process group of its own, with the signals of the
// app's thread unblocked and `SIGPIPE` as by default; it is given each of `descriptors` as the descriptor it maps to,
// /dev/null as its stdin, and no other. Its id.
func spawn(
    _ executable: String,
    arguments: [String],
    environment: [String: String],
    descriptors: [Int32: Int32]
) throws -> pid_t {
    var actions: posix_spawn_file_actions_t?
    posix_spawn_file_actions_init(&actions)
    defer { posix_spawn_file_actions_destroy(&actions) }
    posix_spawn_file_actions_addopen(&actions, 0, "/dev/null", O_RDONLY, 0)
    for (descriptor, target) in descriptors {
        posix_spawn_file_actions_adddup2(&actions, descriptor, target)
    }

    var attributes: posix_spawnattr_t?
    posix_spawnattr_init(&attributes)
    defer { posix_spawnattr_destroy(&attributes) }
    var none = sigset_t()
    sigemptyset(&none)
    var pipeSignal = sigset_t()
    sigemptyset(&pipeSignal)
    sigaddset(&pipeSignal, SIGPIPE)
    posix_spawnattr_setsigmask(&attributes, &none)
    posix_spawnattr_setsigdefault(&attributes, &pipeSignal)
    posix_spawnattr_setpgroup(&attributes, 0)
    let flags = POSIX_SPAWN_SETPGROUP | POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_SETSIGDEF | POSIX_SPAWN_CLOEXEC_DEFAULT
    posix_spawnattr_setflags(&attributes, Int16(flags))

    let argv = ([executable] + arguments).map { strdup($0) } + [nil]
    let envp = environment.map { strdup("\($0.key)=\($0.value)") } + [nil]
    defer {
        for text in argv + envp { free(text) }
    }
    var id: pid_t = 0
    let failure = posix_spawn(&id, executable, &actions, &attributes, argv, envp)
    guard failure == 0 else { throw POSIXError(POSIXErrorCode(rawValue: failure) ?? .EINVAL) }
    return id
}

// Writes all of `data` to `descriptor`, waiting while it is full; false where a write fails.
func writeAll(_ descriptor: Int32, _ data: Data) -> Bool {
    data.withUnsafeBytes { bytes in
        var offset = 0
        while offset < bytes.count {
            let count = write(descriptor, bytes.baseAddress! + offset, bytes.count - offset)
            if count < 0, errno == EINTR { continue }
            guard count > 0 else { return false }
            offset += count
        }
        return true
    }
}

func readBytes(_ descriptor: Int32, _ buffer: inout [UInt8]) -> Int {
    buffer.withUnsafeMutableBytes { bytes in read(descriptor, bytes.baseAddress, bytes.count) }
}

func closeDescriptor(_ descriptor: Int32) {
    close(descriptor)
}

// `descriptor` moved to one at or above `above`, closed in any program executed.
private func raised(_ descriptor: Int32) throws -> Int32 {
    let moved = fcntl(descriptor, F_DUPFD_CLOEXEC, above)
    let failure = lastFailure()
    close(descriptor)
    guard moved >= 0 else { throw failure }
    return moved
}

private func lastFailure() -> POSIXError {
    POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
}
