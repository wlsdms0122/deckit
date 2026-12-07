//
//  WorkspaceSearch.swift
//  FileSystem
//
//  Created by JSilver on 12/7/26.
//

import Foundation
import DeckitKit

// A workspace search, on a task of its own: a pattern can take any time to match, and the module must not wait on it.
// It ends as its walk ends, at the match limit, when it runs out of time or when `stop()` is asked, and what it found
// by then stands. Its answer is `{ files, total, truncated, stoppedBy, warning, pattern }`, each file
// `{ path, matches, mtime }`, each match `{ line, column, length, hit, text }`: lines 1-based, columns 0-based in
// UTF-16 code units.
final class WorkspaceSearch: @unchecked Sendable {
    // MARK: - Property
    private static let fileLimit = 1024 * 1024
    private static let matchLimit = 5000
    private static let textLimit = 400
    private static let time: Duration = .seconds(20)

    private let lock = NSLock()
    private var found: [(path: String, file: Value)] = []
    private var total = 0
    private var stopped = false
    private var answer: CheckedContinuation<Value, Never>?
    private var pattern: Value = .null
    private var timer: Task<Void, Never>?

    var isStopped: Bool {
        lock.withLock { stopped }
    }

    // MARK: - Public
    func run(_ tops: [String], _ pattern: SearchPattern, include: String, exclude: String) async throws -> Value {
        let expression = try pattern.expression()
        let includes = try SearchGlob.globs(include)
        let excludes = try SearchGlob.globs(exclude)
        return await withCheckedContinuation { answer in
            let begun = lock.withLock {
                self.answer = answer
                self.pattern = pattern.value
                return !stopped
            }
            guard begun else { return end("stopped") }
            let timer = Task.detached { [weak self] in
                try? await Task.sleep(for: Self.time)
                guard !Task.isCancelled else { return }
                self?.end("time")
            }
            lock.withLock { self.timer = timer }
            Task.detached { [self] in
                scan(tops, expression, includes, excludes)
            }
        }
    }

    func stop() {
        end("stopped")
    }

    // MARK: - Private
    private func scan(
        _ tops: [String],
        _ expression: NSRegularExpression,
        _ includes: [SearchGlob],
        _ excludes: [SearchGlob]
    ) {
        var unreadable: [String] = []
        var total = 0
        var limited = false
        for top in tops where !limited {
            do {
                try WorkspaceText.walk(top) { file in
                    guard !isStopped else { return false }
                    let inner = String(file.dropFirst(top.count).drop { $0 == "/" })
                    if !includes.isEmpty, !includes.contains(where: { $0.matches(inner) }) { return true }
                    if excludes.contains(where: { $0.matches(inner) }) { return true }
                    guard let read = WorkspaceText.read(file, limit: Self.fileLimit) else { return true }
                    var matches: [Value] = []
                    let lines = read.text.unicodeScalars.split(separator: "\n", omittingEmptySubsequences: false)
                    for (index, scalars) in lines.enumerated() {
                        let line = String(scalars.last == "\r" ? scalars.dropLast() : scalars) as NSString
                        let range = NSRange(location: 0, length: line.length)
                        let found = expression.matches(in: line as String, range: range)
                        for match in found where match.range.length > 0 {
                            if total >= Self.matchLimit {
                                post(file, matches, read.mtime)
                                end("limit")
                                limited = true
                                return false
                            }
                            matches.append(.object([
                                "line": .number(Double(index + 1)),
                                "column": .number(Double(match.range.location)),
                                "length": .number(Double(match.range.length)),
                                "hit": .string(line.substring(with: match.range)),
                                "text": .string(line.length > Self.textLimit
                                    ? line.substring(to: Self.textLimit)
                                    : line as String)
                            ]))
                            total += 1
                        }
                    }
                    post(file, matches, read.mtime)
                    limited = total >= Self.matchLimit
                    return !limited
                }
            } catch {
                unreadable.append(String(describing: error))
            }
        }
        if !isStopped {
            end("", unreadable.isEmpty ? "" : "Some folders could not be read: " + unreadable.joined(separator: "; "))
        }
    }

    private func post(_ file: String, _ matches: [Value], _ mtime: Double) {
        guard !matches.isEmpty else { return }
        lock.withLock {
            guard answer != nil else { return }
            found.append((file, .object(["path": .string(file), "matches": .array(matches), "mtime": .number(mtime)])))
            total += matches.count
        }
    }

    private func end(_ stoppedBy: String, _ warning: String = "") {
        let ended: (CheckedContinuation<Value, Never>, Value)? = lock.withLock {
            stopped = true
            timer?.cancel()
            guard let answer else { return nil }
            self.answer = nil
            let files = found.sorted { $0.path.localizedCompare($1.path) == .orderedAscending }.map(\.file)
            return (answer, .object([
                "files": .array(files),
                "total": .number(Double(total)),
                "truncated": .bool(!stoppedBy.isEmpty),
                "stoppedBy": .string(stoppedBy),
                "warning": .string(warning),
                "pattern": pattern
            ]))
        }
        guard let (answer, value) = ended else { return }
        answer.resume(returning: value)
    }
}
