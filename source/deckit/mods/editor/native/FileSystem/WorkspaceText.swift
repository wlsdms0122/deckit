//
//  WorkspaceText.swift
//  FileSystem
//
//  Created by JSilver on 12/7/26.
//

import Foundation
import DeckitKit

// What the editor reads of a workspace: a folder's entries, its files walked, and a file's text when it is UTF-8
// text. Times are milliseconds since 1970.
enum WorkspaceText {
    private static let skipped: Set<String> = [
        ".git",
        "node_modules",
        ".build",
        "build",
        "DerivedData",
        "Pods",
        "Carthage",
        ".gradle",
        "dist",
        ".next",
        ".venv",
        "venv",
        "__pycache__",
        ".idea",
        ".swiftpm",
        ".DS_Store"
    ]

    // Every write is UTF-8, so a file in another encoding would come back with its bytes replaced. A byte order mark
    // stays a character, so writing the text back writes the mark.
    static func decode(_ data: Data) -> String? {
        guard !data.contains(0) else { return nil }
        var bytes = [UInt8](data)
        bytes.append(0)
        return bytes.withUnsafeBufferPointer { buffer in
            buffer.withMemoryRebound(to: CChar.self) { String(validatingUTF8: $0.baseAddress!) }
        }
    }

    // A file's text and when it changed, or none for one bigger than `limit`, gone or not text.
    static func read(_ file: String, limit: Int) -> (text: String, mtime: Double)? {
        guard let status = status(file),
              status.st_size <= limit,
              let data = FileManager.default.contents(atPath: file),
              let text = decode(data)
        else { return nil }
        return (text, mtime(status))
    }

    static func status(_ path: String) -> stat? {
        var status = stat()
        return stat(path, &status) == 0 ? status : nil
    }

    static func mtime(_ status: stat) -> Double {
        Double(status.st_mtimespec.tv_sec) * 1000 + Double(status.st_mtimespec.tv_nsec) / 1_000_000
    }

    static func isFolder(_ path: String) -> Bool {
        status(path).map { $0.st_mode & S_IFMT == S_IFDIR } ?? false
    }

    // The names in `folder` with their entry kinds (DT_DIR, DT_REG, DT_LNK and the rest), or the errno of a folder
    // that does not read.
    static func entries(_ folder: String) throws(POSIXError) -> [(name: String, kind: Int32)] {
        guard let directory = opendir(folder) else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        defer { closedir(directory) }
        var entries: [(name: String, kind: Int32)] = []
        while let entry = readdir(directory) {
            let name = withUnsafeBytes(of: entry.pointee.d_name) { bytes in
                String(cString: bytes.baseAddress!.assumingMemoryBound(to: CChar.self))
            }
            guard name != ".", name != ".." else { continue }
            var kind = Int32(entry.pointee.d_type)
            if kind == DT_UNKNOWN {
                var status = stat()
                let format = lstat((folder as NSString).appendingPathComponent(name), &status) == 0
                    ? status.st_mode & S_IFMT
                    : 0
                kind = format == S_IFDIR ? DT_DIR : format == S_IFREG ? DT_REG : format == S_IFLNK ? DT_LNK : DT_UNKNOWN
            }
            entries.append((name, kind))
        }
        return entries
    }

    // The files under `root`, each handed to `visit` until it answers false. A folder inside that cannot be read is
    // passed over; the root itself refused is an error, not an empty folder. A link to a file is walked as the file;
    // a link to a folder is not followed, so a link back up never walks a folder twice.
    static func walk(_ root: String, _ visit: (String) -> Bool) throws {
        var folders = [root]
        while let folder = folders.popLast() {
            let entries: [(name: String, kind: Int32)]
            do {
                entries = try Self.entries(folder)
            } catch {
                if folder == root {
                    throw ModuleError("the folder could not be read: \(String(cString: strerror(error.code.rawValue)))")
                }
                continue
            }
            for entry in entries where !skipped.contains(entry.name) {
                let full = (folder as NSString).appendingPathComponent(entry.name)
                if entry.kind == DT_DIR {
                    folders.append(full)
                } else if entry.kind == DT_REG || (entry.kind == DT_LNK && isFile(full)) {
                    guard visit(full) else { return }
                }
            }
        }
    }

    private static func isFile(_ path: String) -> Bool {
        status(path).map { $0.st_mode & S_IFMT == S_IFREG } ?? false
    }
}
