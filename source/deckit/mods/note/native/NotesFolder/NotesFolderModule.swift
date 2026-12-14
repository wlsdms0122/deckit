//
//  NotesFolderModule.swift
//  NotesFolder
//
//  Created by JSilver on 12/14/26.
//

import Foundation
import DeckitKit

// The Note's module: the notes folder under the mod's data, each place in it a path relative to it with "/" between
// parts. Refused of kind OUTSIDE for a place out of it, NOT_NOTE, NOT_FOLDER, GONE, NAME for a hidden name, CHANGED,
// TORN, NO_ROOM, TOO_BIG and NOT_TEXT, and as `files` refuses a name, a move or a trash. Emits `changed(paths)` a
// moment after notes or folders change from outside the module while it watches.
final class NotesFolderModule: NativeModule {
    // MARK: - Property
    private var realRoot: String?
    // Modification times of the module's own writes, so the watch does not report a save as a change from outside.
    private var written: [String: Double] = [:]
    private var notesWatch: NotesWatch?
    private var searches: [String: Task<SearchAnswer, Never>] = [:]

    override var methods: [String: Method] {
        [
            "root": { [unowned self] _ in try .object(["root": .string(notesRoot())]) },
            "tree": { [unowned self] _ in
                let root = try notesRoot()
                return TreeFolder.read(root, root).value
            },
            "list": { [unowned self] args in try list(argument(args, 0)) },
            "read": { [unowned self] args in try NoteText.read(resolveNote(argument(args, 0)).full).value },
            "write": { [unowned self] args in
                try write(argument(args, 0), argument(args, 1), argument(args, 2), argument(args, 3))
            },
            "restore": { [unowned self] args in try restore(argument(args, 0)) },
            "create": { [unowned self] args in try create(argument(args, 0)) },
            "mkdir": { [unowned self] args in try mkdir(argument(args, 0), argument(args, 1)) },
            "rename": { [unowned self] args in try rename(argument(args, 0), argument(args, 1)) },
            "move": { [unowned self] args in try move(argument(args, 0), argument(args, 1)) },
            "discard": { [unowned self] args in try discard(argument(args, 0)) },
            "trash": { [unowned self] args in try trash(argument(args, 0)) },
            "search": { [unowned self] args in try await search(argument(args, 0), argument(args, 1)) },
            "stopSearch": { [unowned self] args in
                searches[Self.key(argument(args, 0))]?.cancel()
                return .null
            },
            "watch": { [unowned self] args in watch(argument(args, 0)) }
        ]
    }

    // MARK: - Public
    // As the run that started it ends: its watch, a change it was about to report, and its searches.
    override func dispose() async {
        notesWatch?.stop()
        notesWatch = nil
        for search in searches.values {
            search.cancel()
        }
    }

    // MARK: - Private
    // Made again on every call: the folder may be deleted from outside the app while this module runs.
    private func notesRoot() throws -> String {
        let root = URL(fileURLWithPath: context.data).standardizedFileURL.path
        try FileManager.default.createDirectory(atPath: root, withIntermediateDirectories: true)
        if let realRoot { return realRoot }
        guard let resolved = realpath(root, nil) else { throw NoteFailure.last() }
        defer { free(resolved) }
        let real = String(cString: resolved)
        realRoot = real
        return real
    }

    private func list(_ folderPath: Value?) throws -> Value {
        let folder = try resolveFolder(folderPath)
        var notes: [Value] = []
        for entry in try FolderEntry.read(folder.full) where entry.isFile && NoteName.isNote(entry.name) {
            let full = (folder.full as NSString).appendingPathComponent(entry.name)
            let name = NoteName.title(entry.name)
            // Gone between the listing and the status.
            guard let status = NoteStatus.of(full), let head = FileHandle(forReadingAtPath: full) else { continue }
            let bytes = (try? head.read(upToCount: 4096)) ?? Data()
            try? head.close()
            let text = String(decoding: bytes, as: UTF8.self)
            let preview = NotePreview.of(
                text.hasPrefix(NoteText.mark) ? String(text.unicodeScalars.dropFirst()) : text,
                name
            )
            notes.append(.object([
                "name": .string(name),
                "path": .string(NoteName.relative(folder.root, full)),
                "mtime": .number(status.mtime),
                "birth": .number(status.birth),
                "preview": .string(preview)
            ]))
        }
        return .array(notes)
    }

    // Written in place so the file keeps its creation date, tags and links. A write cut off halfway would leave the
    // note truncated, so the old version is first copied beside it and flushed, and removed once the new text is
    // down. A backup already there is the last whole version from a failed save and is never overwritten.
    private func write(_ notePath: Value?, _ text: Value?, _ base: Value?, _ options: Value?) throws -> Value {
        let place = try resolveNote(notePath)
        let status = NoteStatus.of(place.full)
        if let base = base?.number {
            guard let status else { throw context.files.refuse("GONE", "the note is no longer there") }
            if abs(status.mtime - base) > 1 {
                throw context.files.refuse("CHANGED", "the note was changed somewhere else")
            }
        }
        var out = text?.string ?? ""
        if options?.member("eol")?.string == "\r\n" {
            out = Pattern("\r?\n").replace(out, "\r\n")
        }
        if case .bool(true)? = options?.member("bom") {
            out = NoteText.mark + out
        }
        // Opened first, so a locked or read-only note fails with nothing touched.
        let descriptor = status == nil
            ? open(place.full, O_RDWR | O_CREAT | O_EXCL, 0o666)
            : open(place.full, O_RDWR)
        guard descriptor >= 0 else { throw NoteFailure.last() }
        defer { close(descriptor) }
        let backup = status.map { NoteBackup.path(place.full, $0.inode) }
        if let backup, !NoteStatus.exists(backup) {
            try NoteBackup.keep(place.full, backup)
        }
        do {
            try NoteBackup.put(descriptor, Data(out.utf8))
        } catch {
            // TORN only when a backup exists to go back to. A file this write made is removed.
            if backup != nil {
                throw context.files.refuse("TORN", "saving stopped partway (\(NoteFailure.code(error)))")
            }
            unlink(place.full)
            throw error
        }
        if let backup {
            unlink(backup)
        }
        return try .object(["mtime": .number(noteWritten(place))])
    }

    private func restore(_ notePath: Value?) throws -> Value {
        let place = try resolveNote(notePath)
        guard let status = NoteStatus.of(place.full),
              case let backup = NoteBackup.path(place.full, status.inode),
              NoteStatus.exists(backup) else {
            throw context.files.refuse("GONE", "there is no earlier version kept for this note")
        }
        let descriptor = open(place.full, O_RDWR)
        guard descriptor >= 0 else { throw NoteFailure.last() }
        do {
            defer { close(descriptor) }
            try NoteBackup.put(descriptor, Data(contentsOf: URL(fileURLWithPath: backup)))
        } catch {
            throw context.files.refuse("TORN", "restoring stopped partway (\(NoteFailure.code(error)))")
        }
        unlink(backup)
        return try .object(["mtime": .number(noteWritten(place))])
    }

    private func create(_ folderPath: Value?) throws -> Value {
        let folder = try resolveFolder(folderPath)
        let full = try context.files.fresh(folder.full, "Untitled", NoteName.suffix) { candidate in
            let descriptor = open(candidate, O_WRONLY | O_CREAT | O_EXCL, 0o666)
            guard descriptor >= 0 else { throw NoteFailure.last() }
            close(descriptor)
        }
        let place = NotePlace(root: folder.root, full: full)
        let mtime = try noteWritten(place)
        return .object([
            "path": .string(NoteName.relative(folder.root, full)),
            "name": .string(NoteName.title(NoteName.last(full))),
            "mtime": .number(mtime)
        ])
    }

    private func mkdir(_ parentPath: Value?, _ name: Value?) throws -> Value {
        let folder = try resolveFolder(parentPath)
        let given = name?.string ?? ""
        let base = try given.isEmpty ? "New Folder" : cleanName(given)
        let full = try context.files.fresh(folder.full, base) { candidate in
            guard Darwin.mkdir(candidate, 0o777) == 0 else { throw NoteFailure.last() }
        }
        return .object(["path": .string(NoteName.relative(folder.root, full)), "name": .string(NoteName.last(full))])
    }

    private func rename(_ entryPath: Value?, _ name: Value?) throws -> Value {
        let place = try resolveEntry(entryPath)
        let to = try context.files.rename(
            place.full,
            cleanName(name?.string ?? "") + (place.isFolder ? "" : NoteName.suffix)
        )
        if !place.isFolder, to != place.full {
            try NoteBackup.carry(place.full, to)
        }
        return .object(["path": .string(NoteName.relative(place.root, to))])
    }

    private func move(_ entryPath: Value?, _ folderPath: Value?) throws -> Value {
        let place = try resolveEntry(entryPath)
        let folder = try resolveFolder(folderPath)
        let to = try context.files.move(place.full, folder.full)
        if !place.isFolder, to != place.full {
            try NoteBackup.carry(place.full, to)
        }
        return .object(["path": .string(NoteName.relative(place.root, to))])
    }

    // Only an empty note: one made and left without a word.
    private func discard(_ notePath: Value?) throws -> Value {
        let place = try resolveNote(notePath)
        guard let status = NoteStatus.of(place.full), status.isFile, status.size == 0 else { return .bool(false) }
        guard unlink(place.full) == 0 else { throw NoteFailure.last() }
        return .bool(true)
    }

    private func trash(_ entryPath: Value?) throws -> Value {
        let place = try resolveEntry(entryPath)
        let status = place.isFolder ? nil : NoteStatus.of(place.full)
        try context.files.trash(place.full)
        if let status, case let backup = NoteBackup.path(place.full, status.inode), NoteStatus.exists(backup) {
            try? context.files.trash(backup)
        }
        return .bool(true)
    }

    // `id` is the asker's own for this search, by which `stopSearch(id)` stops it where it is.
    private func search(_ query: Value?, _ id: Value?) async throws -> Value {
        let root = try notesRoot()
        let text = query?.string ?? ""
        let key = Self.key(id)
        let task = Task.detached { NoteSearch.run(root, text) }
        searches[key] = task
        defer { searches[key] = nil }
        return await task.value.value
    }

    // Asked as a state, on or off.
    private func watch(_ on: Value?) -> Value {
        notesWatch?.stop()
        notesWatch = nil
        guard case .bool(true)? = on, let root = try? notesRoot() else { return .bool(false) }
        notesWatch = NotesWatch(root) { [weak self] paths in
            self?.report(paths)
        }
        return .bool(notesWatch != nil)
    }

    // A path that is gone is reported: it may have been a note or a folder.
    private func report(_ paths: Set<String>) {
        guard let root = realRoot else { return }
        let changed = paths.sorted().filter { path in
            guard let status = NoteStatus.of((root as NSString).appendingPathComponent(path)) else { return true }
            if !status.isFolder, !NoteName.isNote(NoteName.last(path)) { return false }
            guard let own = written[path] else { return true }
            return abs(status.mtime - own) > 1
        }
        if !changed.isEmpty {
            context.emit("changed", .array(changed.map(Value.string)))
        }
    }

    private func noteWritten(_ place: NotePlace) throws -> Double {
        guard let status = NoteStatus.of(place.full) else { throw NoteFailure.last() }
        written[NoteName.relative(place.root, place.full)] = status.mtime
        return status.mtime
    }

    // The nearest existing ancestor is resolved through links and must still be inside the root.
    private func locate(_ relative: Value?) throws -> NotePlace {
        let root = try notesRoot()
        let text = relative?.string ?? ""
        let parts = text.split(separator: "/").map(String.init)
        if text.hasPrefix("/") || text.contains("\\")
            || parts.contains(where: { $0 == ".." || $0 == "." || !NoteName.isVisible($0) }) {
            throw context.files.refuse("OUTSIDE", "not a place in the notes folder: " + text)
        }
        let full = parts.reduce(root) { ($0 as NSString).appendingPathComponent($1) }
        var probe = full
        while true {
            if let resolved = realpath(probe, nil) {
                let real = String(cString: resolved)
                free(resolved)
                if real != root, !real.hasPrefix(root + "/") {
                    throw context.files.refuse("OUTSIDE", "a link out of the notes folder: " + text)
                }
                break
            }
            let up = (probe as NSString).deletingLastPathComponent
            if up == probe { break }
            probe = up
        }
        return NotePlace(root: root, full: full)
    }

    private func resolveNote(_ notePath: Value?) throws -> NotePlace {
        let place = try locate(notePath)
        let text = notePath?.string ?? ""
        if place.full == place.root || !NoteName.isNote(NoteName.last(place.full)) {
            throw context.files.refuse("NOT_NOTE", "not a note: " + text)
        }
        if let status = NoteStatus.of(place.full), !status.isFile {
            throw context.files.refuse("NOT_NOTE", "not a note: " + text)
        }
        return place
    }

    private func resolveFolder(_ folderPath: Value?) throws -> NotePlace {
        let place = try locate(folderPath)
        let text = folderPath?.string ?? ""
        guard let status = NoteStatus.of(place.full) else {
            throw context.files.refuse("GONE", "no such folder: " + text)
        }
        if !status.isFolder { throw context.files.refuse("NOT_FOLDER", "not a folder: " + text) }
        return place
    }

    private func resolveEntry(_ entryPath: Value?) throws -> NotePlace {
        let place = try locate(entryPath)
        let text = entryPath?.string ?? ""
        if place.full == place.root {
            throw context.files.refuse("OUTSIDE", "the notes folder itself is not changed from here")
        }
        guard let status = NoteStatus.link(place.full) else {
            throw context.files.refuse("GONE", "no longer there: " + text)
        }
        if !status.isFolder, !NoteName.isNote(NoteName.last(place.full)) {
            throw context.files.refuse("NOT_NOTE", "not a note: " + text)
        }
        return NotePlace(root: place.root, full: place.full, isFolder: status.isFolder)
    }

    private func cleanName(_ raw: String) throws -> String {
        let name = try context.files.name(raw)
        if !NoteName.isVisible(name) {
            throw context.files.refuse("NAME", "\"\(name)\" cannot be a name: it would be hidden")
        }
        return name
    }

    private func argument(_ args: [Value], _ index: Int) -> Value? {
        args.indices.contains(index) ? args[index] : nil
    }

    // A search's id as the page gives it, a string or a number.
    private static func key(_ id: Value?) -> String {
        switch id {
        case let .string(string)?:
            return "string:" + string

        case let .number(number)?:
            return "number:\(number)"

        default:
            return ""
        }
    }
}
