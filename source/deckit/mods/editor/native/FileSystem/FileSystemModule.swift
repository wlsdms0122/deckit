//
//  FileSystemModule.swift
//  FileSystem
//
//  Created by JSilver on 12/7/26.
//

import Foundation
import DeckitKit

// The Editor's module: reads, writes, lists, watches and searches the files the Editor opens, each path absolute.
// Refused of kind GONE for what is no longer there, NOT_TEXT for what does not open as text, CHANGED for a write
// over a file changed on disk since it was read, and as `files` refuses a name or a move. Emits `changed(folder)` a
// moment after something in a watched folder changes.
final class FileSystemModule: NativeModule {
    // MARK: - Property
    // Big enough for any source file, small enough that a log or a dump is not opened by mistake.
    private static let openLimit = 5 * 1024 * 1024
    nonisolated private static let listedLimit = 300_000
    nonisolated private static let listingTime: TimeInterval = 30
    private static let hidden: Set<String> = [".git", ".DS_Store"]

    // A fresh ask while a listing runs gets the next one, started when that one ends: the walk under way may have
    // passed a folder changed since. Fresh asks made in the meantime share that next listing.
    private var listings: [String: (listing: Task<Value, any Error>, next: Task<Value, any Error>?)] = [:]
    // The view only wants the newest answer, so a new search of a root stops the one before it.
    private var searches: [String: WorkspaceSearch] = [:]
    private var watches: [String: FolderWatch] = [:]

    override var methods: [String: Method] {
        [
            "read": { [unowned self] args in try await read(absolute(args, 0)) },
            "stat": { [unowned self] args in try stat(absolute(args, 0)) },
            "write": { [unowned self] args in
                try await write(absolute(args, 0), argument(args, 1)?.string ?? "", argument(args, 2)?.number)
            },
            "pick": { [unowned self] args in
                try await pick(argument(args, 0)?.string ?? "file", argument(args, 1)?.string ?? "")
            },
            "create": { [unowned self] args in
                let folder = try absolute(args, 0)
                return try .string(context.files.fresh(folder, "untitled") { path in
                    try Self.made(open(path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o666), close)
                })
            },
            "mkdir": { [unowned self] args in
                let folder = try absolute(args, 0)
                return try .string(context.files.fresh(folder, "untitled folder") { path in
                    try Self.made(Darwin.mkdir(path, 0o777))
                })
            },
            "rename": { [unowned self] args in
                try .string(context.files.rename(absolute(args, 0), argument(args, 1)?.string ?? ""))
            },
            "move": { [unowned self] args in
                try .string(context.files.move(absolute(args, 0), absolute(args, 1)))
            },
            "trash": { [unowned self] args in
                try context.files.trash(absolute(args, 0))
                return .bool(true)
            },
            "list": { [unowned self] args in try await list(absolute(args, 0)) },
            "files": { [unowned self] args in
                try await files(absolute(args, 0), fresh: argument(args, 1)?.member("fresh") == .bool(true))
            },
            "watch": { [unowned self] args in
                guard case let .array(folders)? = argument(args, 0) else { return try watch([]) }
                return try watch(folders.map { try absolute([$0], 0) })
            },
            "search": { [unowned self] args in
                try await search(absolute(args, 0), argument(args, 1)?.string ?? "", argument(args, 2))
            }
        ]
    }

    // MARK: - Initializer
    required init(_ context: ModuleContext) {
        super.init(context)
    }

    // MARK: - Public
    // As the run that started it ends: its watches, and its searches.
    override func dispose() async {
        for watch in watches.values {
            watch.stop()
        }
        watches = [:]
        for search in searches.values {
            search.stop()
        }
    }

    // MARK: - Private
    private func read(_ file: String) async throws -> Value {
        guard let status = WorkspaceText.status(file) else { throw context.files.refuse("GONE", "no such file") }
        guard status.st_mode & S_IFMT == S_IFREG else { throw context.files.refuse("NOT_TEXT", "not a file") }
        guard status.st_size <= Self.openLimit else {
            let size = (Double(status.st_size) / 1024 / 1024).rounded()
            throw context.files.refuse("NOT_TEXT", "too big to open here (\(Int(size)) MB)")
        }
        let text = try await Task.detached {
            guard let data = FileManager.default.contents(atPath: file) else { throw Self.failure(file) }
            return WorkspaceText.decode(data)
        }.value
        guard let text else { throw context.files.refuse("NOT_TEXT", "not a UTF-8 text file") }
        return .object(["text": .string(text), "mtime": .number(WorkspaceText.mtime(status))])
    }

    private func stat(_ path: String) throws -> Value {
        guard let status = WorkspaceText.status(path) else {
            return .object(["exists": .bool(false), "mtime": .number(0)])
        }
        return .object(["exists": .bool(true), "mtime": .number(WorkspaceText.mtime(status))])
    }

    // In place, not a temporary file and a rename: a rename breaks hard links and looks like a delete to watchers.
    private func write(_ file: String, _ text: String, _ seen: Double?) async throws -> Value {
        if let seen, let now = WorkspaceText.status(file).map(WorkspaceText.mtime), abs(now - seen) > 1 {
            throw context.files.refuse("CHANGED", "changed on disk since it was opened")
        }
        try await Task.detached {
            let descriptor = open(file, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0o666)
            guard descriptor >= 0 else { throw Self.failure(file) }
            defer { close(descriptor) }
            var bytes = Array(text.utf8)[...]
            while !bytes.isEmpty {
                let count = bytes.withUnsafeBytes { Darwin.write(descriptor, $0.baseAddress, $0.count) }
                if count < 0, errno == EINTR { continue }
                guard count >= 0 else { throw Self.failure(file) }
                bytes = bytes.dropFirst(count)
            }
        }.value
        guard let status = WorkspaceText.status(file) else { throw Self.failure(file) }
        return .object(["mtime": .number(WorkspaceText.mtime(status))])
    }

    // A sheet on the window the page is shown in.
    private func pick(_ what: String, _ suggested: String) async throws -> Value {
        if what == "save" {
            let properties: [Value] = [.string("createDirectory"), .string("showHiddenFiles")]
            var options: [String: Value] = ["properties": .array(properties)]
            if !suggested.isEmpty {
                options["defaultPath"] = .string(suggested)
            }
            let picked = try await context.page.showSaveDialog(.object(options))
            guard picked.member("canceled") != .bool(true),
                  let path = picked.member("filePath")?.string,
                  !path.isEmpty
            else { return .array([]) }
            return .array([.string(path)])
        }
        let properties = what == "folder"
            ? ["openDirectory", "createDirectory", "showHiddenFiles"]
            : ["openFile", "multiSelections", "showHiddenFiles"]
        let options: Value = .object(["properties": .array(properties.map(Value.string))])
        let picked = try await context.page.showOpenDialog(options)
        guard picked.member("canceled") != .bool(true), case let .array(paths) = picked.member("filePaths") else {
            return .array([])
        }
        return .array(paths)
    }

    // Folders first, then by name as a person reads it: case and accents aside, numbers by value.
    private func list(_ folder: String) async throws -> Value {
        let entries: [(name: String, kind: Int32)]
        do {
            entries = try WorkspaceText.entries(folder)
        } catch where error.code == .ENOENT || error.code == .ENOTDIR {
            throw context.files.refuse("GONE", "that folder is no longer there")
        } catch {
            throw ModuleError(String(cString: strerror(error.code.rawValue)))
        }
        let listed = entries
            .filter { !Self.hidden.contains($0.name) }
            .map { entry in
                let path = (folder as NSString).appendingPathComponent(entry.name)
                let isFolder = entry.kind == DT_LNK ? WorkspaceText.isFolder(path) : entry.kind == DT_DIR
                return (name: entry.name, path: path, folder: isFolder)
            }
            .sorted { left, right in
                guard left.folder == right.folder else { return left.folder }
                let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive, .numeric]
                return left.name.compare(right.name, options: options, locale: .current) == .orderedAscending
            }
        return .array(listed.map { entry in
            .object(["name": .string(entry.name), "path": .string(entry.path), "folder": .bool(entry.folder)])
        })
    }

    private func files(_ root: String, fresh: Bool) async throws -> Value {
        guard let underWay = listings[root] else { return try await startListing(root).value }
        guard fresh else { return try await underWay.listing.value }
        if underWay.next == nil {
            listings[root]?.next = Task { [unowned self] in
                _ = try? await underWay.listing.value
                return try await startListing(root).value
            }
        }
        return try await listings[root]!.next!.value
    }

    private func startListing(_ root: String) -> Task<Value, any Error> {
        let listing = Task.detached { try Self.listFiles(root) }
        listings[root] = (listing, nil)
        Task { [weak self] in
            _ = try? await listing.value
            guard let self, let underWay = listings[root], underWay.listing == listing, underWay.next == nil else {
                return
            }
            listings[root] = nil
        }
        return listing
    }

    nonisolated private static func listFiles(_ root: String) throws -> Value {
        var listed: [String] = []
        let deadline = Date().addingTimeInterval(listingTime)
        var truncated = false
        try WorkspaceText.walk(root) { file in
            listed.append(String(file.dropFirst(root.count).drop { $0 == "/" }))
            truncated = listed.count >= listedLimit || Date() > deadline
            return !truncated
        }
        listed.sort { $0.utf16.lexicographicallyPrecedes($1.utf16) }
        return .object(["files": .array(listed.map(Value.string)), "truncated": .bool(truncated)])
    }

    // The folders of the open files, the whole set replaced. A folder that cannot be watched is left to the view's
    // check when it appears; one whose watch ends is heard as changed once, so the view checks its files then.
    private func watch(_ folders: [String]) throws -> Value {
        let wanted = Set(folders)
        for (folder, watch) in watches where !wanted.contains(folder) {
            watch.stop()
            watches[folder] = nil
        }
        for folder in wanted where watches[folder] == nil {
            watches[folder] = FolderWatch(folder) { [weak self] watch, ended in
                guard let self, watches[watch.folder] === watch else { return }
                if ended {
                    watches[watch.folder] = nil
                }
                context.emit("changed", .string(watch.folder))
            }
        }
        var answered = Set<String>()
        return .array(folders.filter { watches[$0] != nil && answered.insert($0).inserted }.map(Value.string))
    }

    private func search(_ root: String, _ query: String, _ options: Value?) async throws -> Value {
        searches[root]?.stop()
        guard !query.isEmpty else { return Self.searched([], truncated: false, stoppedBy: "") }
        let search = WorkspaceSearch()
        searches[root] = search
        defer {
            if searches[root] === search {
                searches[root] = nil
            }
        }
        let (tops, warning) = try searchRoots(root, options?.member("folders"))
        guard !search.isStopped else { return Self.searched([], truncated: true, stoppedBy: "stopped") }
        let pattern = SearchPattern(
            query,
            regex: options?.member("regex") == .bool(true),
            caseSensitive: options?.member("caseSensitive") == .bool(true),
            word: options?.member("word") == .bool(true)
        )
        let found = try await search.run(
            tops,
            pattern,
            include: options?.member("include")?.string ?? "",
            exclude: options?.member("exclude")?.string ?? ""
        )
        guard case var .object(members) = found else { return found }
        let warnings = [warning, members["warning"]?.string ?? ""].filter { !$0.isEmpty }
        members["warning"] = .string(warnings.joined(separator: ". "))
        return .object(members)
    }

    // A folder gone since it was picked is reported here only: refused when all are gone, a warning otherwise.
    private func searchRoots(_ root: String, _ folders: Value?) throws -> (tops: [String], warning: String) {
        guard case let .array(folders)? = folders else { return try searchRoots(root, .array([])) }
        let picked = Set(folders.compactMap { folder in
            folder.string.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "/")) }
        }.filter { !$0.isEmpty }).sorted { $0.utf16.lexicographicallyPrecedes($1.utf16) }
        let kept = picked.enumerated()
            .filter { index, folder in !picked[..<index].contains { folder.hasPrefix($0 + "/") } }
            .map(\.element)
        var tops: [String] = []
        var gone: [String] = []
        for folder in kept.isEmpty ? [""] : kept {
            let full = folder.isEmpty ? root : (root as NSString).appendingPathComponent(folder)
            if WorkspaceText.isFolder(full) {
                tops.append(full)
            } else {
                gone.append(folder)
            }
        }
        // A path is never the first word: it is shown as a sentence, which would capitalise it.
        let goneMessage = "No longer there: " + gone.joined(separator: ", ")
        guard !tops.isEmpty else {
            throw context.files.refuse("GONE", kept.isEmpty ? "The workspace's folder is no longer there" : goneMessage)
        }
        return (tops, gone.isEmpty ? "" : goneMessage)
    }

    private func argument(_ args: [Value], _ index: Int) -> Value? {
        args.indices.contains(index) ? args[index] : nil
    }

    private func absolute(_ args: [Value], _ index: Int) throws -> String {
        let text = argument(args, index)?.string ?? ""
        guard text.hasPrefix("/") else { throw ModuleError("not an absolute path: \(text)") }
        return text
    }

    private static func searched(_ files: [Value], truncated: Bool, stoppedBy: String) -> Value {
        .object([
            "files": .array(files),
            "total": .number(0),
            "truncated": .bool(truncated),
            "stoppedBy": .string(stoppedBy),
            "warning": .string("")
        ])
    }

    // What `files.fresh` hands `make`: the result of a call that answers -1 and sets errno where it fails.
    private static func made(_ result: Int32, _ then: (Int32) -> Int32 = { $0 }) throws {
        guard result >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        _ = then(result)
    }

    nonisolated private static func failure(_ path: String) -> ModuleError {
        ModuleError("\(String(cString: strerror(errno))): \(path)")
    }
}
