//
//  Daemon.swift
//  Forge
//
//  Created by JSilver on 12/14/26.
//

import Foundation
import DeckitKit

// A forge daemon started in a session of its own, so it outlives the module's process group: standard input empty,
// standard output and error appended to `log`, and descriptor 3 a pipe the daemon writes its bootstrap token to.
struct Daemon {
    // MARK: - Property
    let executable: URL
    let arguments: [String]
    let environment: [String: String]
    let folder: URL
    let log: URL

    // MARK: - Public
    // Starts it and answers the first line written to descriptor 3 in 10 s, or nil, when the daemon is killed.
    func start() async throws -> String? {
        try await Task.detached { [self] in try launch() }.value
    }

    // MARK: - Private
    private func launch() throws -> String? {
        var ends: [Int32] = [0, 0]
        guard pipe(&ends) == 0 else { throw failure(errno) }
        let output = open(log.path, O_WRONLY | O_APPEND | O_CREAT | O_CLOEXEC, 0o644)
        guard output >= 0 else {
            let number = errno
            close(ends[0])
            close(ends[1])
            throw failure(number)
        }
        defer { close(ends[0]) }
        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_addopen(&actions, 0, "/dev/null", O_RDONLY, 0)
        posix_spawn_file_actions_adddup2(&actions, output, 1)
        posix_spawn_file_actions_adddup2(&actions, output, 2)
        posix_spawn_file_actions_adddup2(&actions, ends[1], 3)
        posix_spawn_file_actions_addchdir_np(&actions, folder.path)
        var attributes: posix_spawnattr_t?
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }
        // No signal blocked and every signal at its default: the spawning thread's mask and this process's ignored
        // SIGPIPE are not the daemon's.
        var none = sigset_t()
        var every = sigset_t()
        sigemptyset(&none)
        sigfillset(&every)
        posix_spawnattr_setsigmask(&attributes, &none)
        posix_spawnattr_setsigdefault(&attributes, &every)
        let flags = POSIX_SPAWN_SETSID | POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_SETSIGDEF | POSIX_SPAWN_CLOEXEC_DEFAULT
        posix_spawnattr_setflags(&attributes, Int16(flags))
        let words = [executable.path] + arguments
        let names = environment.map { $0.key + "=" + $0.value }
        var argv = words.map { strdup($0) } + [nil]
        var envp = names.map { strdup($0) } + [nil]
        defer {
            argv.forEach { free($0) }
            envp.forEach { free($0) }
        }
        var pid: pid_t = 0
        let status = posix_spawn(&pid, executable.path, &actions, &attributes, &argv, &envp)
        close(output)
        close(ends[1])
        guard status == 0 else { throw failure(status) }
        reap(pid)
        let token = bootstrap(ends[0])
        if token == nil { kill(pid, SIGKILL) }
        return token
    }

    // The first line on `descriptor`, what came before its end, or nil after 10 s.
    private func bootstrap(_ descriptor: Int32) -> String? {
        let until = Date().addingTimeInterval(10)
        var received = Data()
        var buffer = [UInt8](repeating: 0, count: 512)
        while true {
            let left = Int32(max(0, until.timeIntervalSinceNow * 1000))
            var watched = pollfd(fd: descriptor, events: Int16(POLLIN), revents: 0)
            guard left > 0, poll(&watched, 1, left) > 0 else { return nil }
            let count = read(descriptor, &buffer, buffer.count)
            if count <= 0 { return Self.token(received) }
            received.append(contentsOf: buffer[0..<count])
            if let newline = received.firstIndex(of: 10) { return Self.token(received[..<newline]) }
        }
    }

    // The daemon is waited for as it ends, so that it is gone, not left a zombie of this process.
    private func reap(_ pid: pid_t) {
        let waiting = Thread {
            var status: Int32 = 0
            waitpid(pid, &status, 0)
        }
        waiting.name = "forge.daemon.reap"
        waiting.start()
    }

    private func failure(_ number: Int32) -> CommandFailure {
        .notStarted(program: "forge", reason: String(cString: strerror(number)))
    }

    private static func token(_ data: Data) -> String? {
        let token = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return token.isEmpty ? nil : token
    }
}
