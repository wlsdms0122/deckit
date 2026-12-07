//
//  Log.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// Deckit's log: each line on the standard error, tagged `[deckit]`, and in `<name>.log` in `folder`, kept under
// `limit` bytes by moving it aside to `<name>.1.log`. An entry is one line: `<time> [<where>] <level>: <text>`.
// Writing never throws: a file that cannot be opened is written to nowhere.
public final class Log: @unchecked Sendable {
    // MARK: - Property
    public enum Level: String, Sendable {
        case info
        case warn
        case error
    }

    public let file: URL
    private let aside: URL
    private let limit: Int
    // What follows is read and written under `lock`.
    private let lock = NSLock()
    private var handle: FileHandle?
    private var written = 0

    // MARK: - Initializer
    public init(folder: URL, name: String, limit: Int = 1024 * 1024) {
        file = folder.appending(path: name + ".log")
        aside = folder.appending(path: name + ".1.log")
        self.limit = limit
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        written = (try? FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int) ?? 0
        if written > limit {
            rotate()
        } else {
            open()
        }
    }

    deinit {
        try? handle?.close()
    }

    // MARK: - Public
    public func info(_ text: String, from place: String = "main") {
        write(text, level: .info, from: place)
    }

    public func warn(_ text: String, from place: String = "main") {
        write(text, level: .warn, from: place)
    }

    public func error(_ text: String, from place: String = "main") {
        write(text, level: .error, from: place)
    }

    public func write(_ text: String, level: Level, from place: String) {
        try? FileHandle.standardError.write(contentsOf: Data("[deckit] \(text)\n".utf8))
        let said = text.replacing(/\r\n|[\n\r\u{85}\u{2028}\u{2029}]/, with: "\\n")
        let time = Date.now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: true))
        let line = Data("\(time) [\(place)] \(level.rawValue): \(said)\n".utf8)
        lock.withLock {
            guard let handle else { return }

            try? handle.write(contentsOf: line)
            written += line.count
            if written > limit { rotate() }
        }
    }

    // MARK: - Private
    private func open() {
        if !FileManager.default.fileExists(atPath: file.path) {
            FileManager.default.createFile(atPath: file.path, contents: nil)
        }
        handle = try? FileHandle(forWritingTo: file)
        _ = try? handle?.seekToEnd()
    }

    private func rotate() {
        try? handle?.close()
        handle = nil
        try? FileManager.default.removeItem(at: aside)
        try? FileManager.default.moveItem(at: file, to: aside)
        written = 0
        open()
    }
}
