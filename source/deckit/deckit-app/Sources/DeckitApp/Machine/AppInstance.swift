//
//  AppInstance.swift
//  DeckitApp
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import Foundation

// The one instance of the app on a data folder: it holds an exclusive lock on the folder's `instance.lock` while it
// lives, and a second instance on the folder tells it and ends. A restart quits the app as a quit does, then starts
// it again with the same bundle, arguments and environment, the new instance waiting for the lock.
@MainActor
final class AppInstance {
    // MARK: - Property
    private static let second = Notification.Name("deckit.second-instance")
    private static let restarted = "DECKIT_RESTARTED"

    private let data: URL
    private let inactive: Bool
    private var lock: Int32?
    private var restarting = false
    private var starting: CheckedContinuation<Void, Never>?

    // MARK: - Initializer
    init(data: URL, inactive: Bool) {
        self.data = data
        self.inactive = inactive
    }

    // MARK: - Public
    // Takes the folder's lock, as long as 10 s for an instance a restart started. Where another instance holds it,
    // that one is told and this one ends.
    func take(shown: @escaping @MainActor @Sendable () -> Void) {
        let waiting = ProcessInfo.processInfo.environment[Self.restarted] == "1"
        guard let lock = Self.lock(in: data, waiting: waiting ? 10 : 0) else {
            DistributedNotificationCenter.default().postNotificationName(
                Self.second,
                object: data.path,
                userInfo: nil,
                deliverImmediately: true
            )
            RunLoop.main.run(until: Date().addingTimeInterval(0.3))
            exit(0)
        }
        self.lock = lock
        DistributedNotificationCenter.default().addObserver(
            forName: Self.second,
            object: data.path,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated { shown() }
        }
    }

    // Quits the app on the next turn of the main loop, so that the call asking for it returns first.
    func restart() {
        restarting = true
        DispatchQueue.main.async { NSApp.terminate(nil) }
    }

    // Starts the next instance where a restart asked for it, once the mods stopped, waiting as long as 5 s for it to
    // be made; the lock is let go as this process ends.
    func end() async {
        guard restarting else { return }
        let process = ProcessInfo.processInfo
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = !inactive
        configuration.createsNewApplicationInstance = true
        configuration.arguments = Array(process.arguments.dropFirst())
        configuration.environment = process.environment.merging([Self.restarted: "1"]) { _, restarted in restarted }
        await withCheckedContinuation { (started: CheckedContinuation<Void, Never>) in
            starting = started
            NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, error in
                if let error { NSLog("[deckit] could not start again: \(error)") }
                Task { @MainActor in self.started() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                MainActor.assumeIsolated { self.started() }
            }
        }
    }

    // MARK: - Private
    private func started() {
        starting?.resume()
        starting = nil
    }

    private static func lock(in data: URL, waiting seconds: Double) -> Int32? {
        try? FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
        let path = data.appending(path: "instance.lock").path
        let file = open(path, O_CREAT | O_RDWR | O_CLOEXEC, 0o644)
        guard file >= 0 else { return nil }
        let until = Date().addingTimeInterval(seconds)
        repeat {
            if flock(file, LOCK_EX | LOCK_NB) == 0 { return file }
            usleep(100_000)
        } while Date() < until
        close(file)
        return nil
    }
}
