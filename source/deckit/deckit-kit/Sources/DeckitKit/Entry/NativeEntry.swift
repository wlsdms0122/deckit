//
//  NativeEntry.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import DeckitWire

// Where a native executable starts.
public enum NativeEntry {
    // MARK: - Property
    // The longest line read from the app, in bytes.
    private static let limit = 16 << 20

    // MARK: - Initializer
    // MARK: - Public
    // Runs `type` as a module on the connection the app handed as descriptor 3 (`DECKIT_CHANNEL=3`): its socket read
    // off the main thread, its methods run on the main actor, a watchdog off the main thread. At the end of its stream
    // the process ends, and its group with it where it leads one. Without a connection it says so and exits.
    public static func module(_ type: NativeModule.Type) -> Never {
        guard ProcessInfo.processInfo.environment["DECKIT_CHANNEL"] == "3", fcntl(3, F_GETFD) >= 0 else {
            log("no connection to the app: a module runs as the app starts it, on descriptor 3 (DECKIT_CHANNEL=3)")
            exit(1)
        }
        signal(SIGPIPE, SIG_IGN)
        let connection = Connection(descriptor: 3)
        let host = MainActor.assumeIsolated { ModuleHost(type, connection: connection) }
        Watchdog.start(limit: .seconds(1))
        let reading = Thread {
            connection.read(limit: limit) { envelope in
                DispatchQueue.main.async { MainActor.assumeIsolated { host.heard(envelope) } }
            }
            if getpgrp() == getpid() {
                signal(SIGTERM, SIG_IGN)
                kill(0, SIGTERM)
            }
            exit(0)
        }
        reading.name = "deckit.kit.connection"
        reading.start()
        while true { RunLoop.main.run(mode: .default, before: .distantFuture) }
    }

    // MARK: - Private
}
