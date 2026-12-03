//
//  Files.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// What changes a person's files without losing one. A refusal is a `ModuleError` whose `kind` says which: `NAME`,
// `EXISTS`, `GONE`, `INTO_ITSELF` or `OTHER_DISK`.
public struct Files: Sendable {
    // MARK: - Property
    // MARK: - Initializer
    init() {}

    // MARK: - Public
    // A refusal a person can act on, `kind` saying which.
    public func refuse(_ kind: String, _ message: String) -> ModuleError {
        ModuleError(kind: kind, message)
    }

    // `raw` as a name, its control characters left out and its ends trimmed. The colon is how the system's file
    // browser writes a slash, so it is refused with the slash.
    public func name(_ raw: String) throws -> String {
        let written = String(String.UnicodeScalarView(raw.unicodeScalars.filter { $0.value > 0x1F }))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !written.isEmpty, written != ".", written != "..", !written.contains("/"), !written.contains(":") else {
            throw refuse("NAME", "\"\(written)\" cannot be a name: no / or :")
        }
        return written
    }

    // Makes something new in `folder` under the first free name of `base`, `base 2` and on, with `extension`, and
    // answers its path. `make(path)` refuses what is already there (`EEXIST`), so two made at once never share a name.
    public func fresh(
        _ folder: String,
        _ base: String,
        _ extension: String = "",
        make: (String) throws -> Void
    ) throws -> String {
        for count in 1..<10000 {
            let name = (count == 1 ? base : "\(base) \(count)") + `extension`
            let file = (folder as NSString).appendingPathComponent(name)
            do {
                try make(file)
                return file
            } catch {
                guard Self.exists(error) else { throw error }
            }
        }
        throw refuse("NAME", "no free name for \(base)")
    }

    // Renames `path` to `name` in its folder, and answers its new path.
    public func rename(_ path: String, _ name: String) throws -> String {
        let folder = (path as NSString).deletingLastPathComponent as NSString
        return try put(path, folder.appendingPathComponent(self.name(name)))
    }

    // Moves `path` into `folder`, and answers its new path. Into-itself is judged on real paths: a link to a folder
    // inside it is still inside it. Another disk shows as the rename's `EXDEV`.
    public func move(_ path: String, _ folder: String) throws -> String {
        guard let own = Self.status(path) else { throw refuse("GONE", "it is no longer there") }
        guard let into = Self.real(folder) else { throw refuse("GONE", "the folder is no longer there") }
        let here = own.st_mode & S_IFMT == S_IFLNK ? path : Self.real(path) ?? path
        if into == here || into.hasPrefix(here + "/") {
            throw refuse("INTO_ITSELF", "a folder cannot go inside itself")
        }
        let name = (path as NSString).lastPathComponent
        do {
            return try put(path, (folder as NSString).appendingPathComponent(name))
        } catch let error as POSIXError where error.code == .EXDEV {
            throw refuse("OTHER_DISK", "\"\(name)\" is on another disk than that folder; copy it there instead")
        }
    }

    // Moves `path` to the system's Trash.
    public func trash(_ path: String) throws {
        try FileManager.default.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: nil)
    }

    // MARK: - Private
    // Another entry is told by device and inode, not by spelling: on a disk that ignores case, "readme" found for
    // "README" is the file being renamed.
    private func put(_ from: String, _ to: String) throws -> String {
        guard to != from else { return to }
        guard let own = Self.status(from) else { throw refuse("GONE", "it is no longer there") }
        if let there = Self.status(to), there.st_dev != own.st_dev || there.st_ino != own.st_ino {
            throw refuse("EXISTS", "\"\((to as NSString).lastPathComponent)\" is already there")
        }
        guard Foundation.rename(from, to) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        return to
    }

    private static func status(_ path: String) -> stat? {
        var status = stat()
        return lstat(path, &status) == 0 ? status : nil
    }

    private static func real(_ path: String) -> String? {
        guard let resolved = realpath(path, nil) else { return nil }
        defer { free(resolved) }
        return String(cString: resolved)
    }

    private static func exists(_ error: any Error) -> Bool {
        switch error {
        case let error as POSIXError:
            error.code == .EEXIST

        case let error as CocoaError:
            error.code == .fileWriteFileExists

        default:
            false
        }
    }
}
