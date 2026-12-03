//
//  Watchdog.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// Off the main thread, asks the main queue to answer every quarter second, and logs a main thread that has not
// answered within `limit`, and again once it answers.
enum Watchdog {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    static func start(limit: Duration) {
        let thread = Thread {
            while true {
                let answered = DispatchSemaphore(value: 0)
                let asked = ContinuousClock.now
                DispatchQueue.main.async { answered.signal() }
                if answered.wait(timeout: .now() + .milliseconds(Int(limit / .milliseconds(1)))) == .timedOut {
                    log("the main thread is blocked past \(limit)")
                    answered.wait()
                    log("the main thread was blocked for \(ContinuousClock.now - asked)")
                }
                Thread.sleep(forTimeInterval: 0.25)
            }
        }
        thread.name = "deckit.kit.watchdog"
        thread.start()
    }

    // MARK: - Private
}

// Writes `line` to stderr, which the app logs under the module's id.
func log(_ line: String) {
    FileHandle.standardError.write(Data((line + "\n").utf8))
}
