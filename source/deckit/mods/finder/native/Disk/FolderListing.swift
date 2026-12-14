//
//  FolderListing.swift
//  Disk
//
//  Created by JSilver on 12/14/26.
//

import Foundation
import DeckitKit

// What is in a folder, its names in byte order, `.DS_Store` left out and a name that no longer reads left out. Each
// entry: `name`, `path`, `extension` (lower case, none for a name that starts with its only dot), `link`, `kind`
// (`file`, `folder`, or `package` for a folder shown as one item), `size` (null for a folder or a dangling link),
// `mtime` in milliseconds and `hidden`. A link answers of what it points at.
enum FolderListing {
    private static let packageExtensions: Set<String> = [
        "app",
        "xcodeproj",
        "xcworkspace",
        "playground",
        "pages",
        "numbers",
        "key",
        "rtfd",
        "photoslibrary",
        "bundle",
        "prefpane",
        "plugin",
        "kext",
        "qlgenerator",
        "mdimporter"
    ]
    private static let errorNames: [POSIXErrorCode: String] = [
        .EACCES: "EACCES",
        .EPERM: "EPERM",
        .ENOENT: "ENOENT",
        .ENOTDIR: "ENOTDIR"
    ]

    // Throws the errno of a folder that does not read.
    static func entries(_ folder: String) throws -> [Value] {
        guard let stream = opendir(folder) else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        defer { closedir(stream) }
        var names: [String] = []
        while let entry = readdir(stream) {
            let length = Int(entry.pointee.d_namlen)
            let name = withUnsafeBytes(of: entry.pointee.d_name) { bytes in
                String(decoding: bytes.prefix(length), as: UTF8.self)
            }
            if name != "." && name != ".." && name != ".DS_Store" {
                names.append(name)
            }
        }
        return names
            .sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
            .compactMap { describe(folder, $0) }
    }

    // The message of a folder that does not read: its errno's name, what it means, and the folder.
    static func message(_ error: POSIXError, _ folder: String) -> String {
        let meaning = String(cString: strerror(error.code.rawValue)).lowercased()
        return "\(errorNames[error.code] ?? "ERROR"): \(meaning), scandir '\(folder)'"
    }

    private static func describe(_ folder: String, _ name: String) -> Value? {
        let path = (folder as NSString).appendingPathComponent(name)
        var status = stat()
        guard lstat(path, &status) == 0 else { return nil }
        let link = status.st_mode & S_IFMT == S_IFLNK
        var dangling = false
        if link {
            var target = stat()
            if stat(path, &target) == 0 {
                status = target
            } else {
                dangling = true
            }
        }
        let fileExtension = fileExtension(name)
        let isFolder = !dangling && status.st_mode & S_IFMT == S_IFDIR
        let kind = !isFolder ? "file" : packageExtensions.contains(fileExtension) ? "package" : "folder"
        let modified = Double(status.st_mtimespec.tv_sec) * 1000 + Double(status.st_mtimespec.tv_nsec) / 1_000_000
        return .object([
            "name": .string(name),
            "path": .string(path),
            "extension": .string(fileExtension),
            "link": .bool(link),
            "kind": .string(kind),
            "size": isFolder || dangling ? .null : .number(Double(status.st_size)),
            "mtime": .number(modified),
            "hidden": .bool(name.hasPrefix("."))
        ])
    }

    private static func fileExtension(_ name: String) -> String {
        guard let dot = name.lastIndex(of: "."), dot > name.startIndex else { return "" }
        return name[name.index(after: dot)...].lowercased()
    }
}
