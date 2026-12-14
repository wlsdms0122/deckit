//
//  LineReader.swift
//  Forge
//
//  Created by JSilver on 12/14/26.
//

import Foundation

// The lines read from `handle` as they come, each handed to `line` without its newline; `finish()` reads what is left.
final class LineReader: @unchecked Sendable {
    // MARK: - Property
    private let handle: FileHandle
    private let line: @Sendable (String) -> Void
    private let lock = NSLock()
    private var pending = Data()

    // MARK: - Initializer
    init(_ handle: FileHandle, line: @escaping @Sendable (String) -> Void) {
        self.handle = handle
        self.line = line
        handle.readabilityHandler = { [weak self] handle in
            self?.take(handle.availableData)
        }
    }

    // MARK: - Public
    func finish() {
        handle.readabilityHandler = nil
        take((try? handle.readToEnd()) ?? Data())
    }

    // MARK: - Private
    private func take(_ data: Data) {
        lock.lock()
        defer { lock.unlock() }
        pending.append(data)
        while let newline = pending.firstIndex(of: 10) {
            line(String(decoding: pending[pending.startIndex..<newline], as: UTF8.self))
            pending.removeSubrange(pending.startIndex...newline)
        }
    }
}
