//
//  NSApplication+Quit.swift
//  DeckitApp
//
//  Created by JSilver on 12/16/26.
//

import AppKit

extension NSApplication {
    // MARK: - Public
    // Terminates from the main run loop, outside any block of the main queue: a quit held until later waits in a run
    // loop of its own, where the main queue's blocks, and the tasks of the main actor that end the quit, run only if
    // the quit was not asked from one of them.
    func quit() {
        RunLoop.main.perform(inModes: [.common]) { self.terminate(nil) }
    }
}
