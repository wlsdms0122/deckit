//
//  DiskModule.swift
//  Disk
//
//  Created by JSilver on 12/14/26.
//

import AppKit
import QuickLookThumbnailing
import DeckitKit

// The Finder's module: the places, folders, icons and thumbnails the Finder shows, and the changes it makes, each
// path absolute. Refused of kind NOT_PERMITTED for a folder not given to read, and as `files` refuses a name, a move
// or a trash. Emits `changed(folder)` a moment after something in a watched folder changes, and `unwatched(folder)`
// when a watched folder goes.
final class DiskModule: NativeModule {
    // MARK: - Property
    private static let privacySettings = "x-apple.systempreferences:"
        + "com.apple.preference.security?Privacy_FilesAndFolders"
    private static let iconPoints: CGFloat = 32

    // In the order they were started.
    private var watches: [FolderWatch] = []
    private var drawing: [ObjectIdentifier: QLThumbnailGenerator.Request] = [:]
    private var previewing = false

    override var methods: [String: Method] {
        [
            "places": { [unowned self] _ in places() },
            "list": { [unowned self] args in try list(absolute(args, 0)) },
            "mkdir": { [unowned self] args in
                try .string(context.files.fresh(absolute(args, 0), "untitled folder") { path in
                    guard Darwin.mkdir(path, 0o777) == 0 else {
                        throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
                    }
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
            "exists": { [unowned self] args in exists(try? absolute(args, 0)) },
            "icons": { [unowned self] args in icons(argument(args, 0)) },
            "thumbnail": { [unowned self] args in try await thumbnail(absolute(args, 0), argument(args, 1)) },
            "watch": { [unowned self] args in try watch(argument(args, 0)) },
            "privacySettings": { _ in
                guard let address = URL(string: Self.privacySettings) else { return .bool(false) }
                _ = NSWorkspace.shared.open(address)
                return .bool(true)
            },
            "quickLook": { [unowned self] args in try await quickLook(absolute(args, 0), argument(args, 1)) },
            "closeQuickLook": { [unowned self] _ in
                await closeQuickLook()
                return .bool(true)
            }
        ]
    }

    // MARK: - Public
    // As the run that started it ends: its watches, the thumbnails being drawn, and a preview it showed.
    override func dispose() async {
        for watch in watches {
            watch.stop()
        }
        watches = []
        for request in drawing.values {
            QLThumbnailGenerator.shared.cancel(request)
        }
        drawing = [:]
        await closeQuickLook()
    }

    // MARK: - Private
    private func places() -> Value {
        let environment = ProcessInfo.processInfo.environment["HOME"] ?? ""
        let home = environment.isEmpty ? NSHomeDirectory() : environment
        let places = [
            ("home", (home as NSString).lastPathComponent, home),
            ("desktop", "Desktop", (home as NSString).appendingPathComponent("Desktop")),
            ("documents", "Documents", (home as NSString).appendingPathComponent("Documents")),
            ("downloads", "Downloads", (home as NSString).appendingPathComponent("Downloads")),
            ("applications", "Applications", "/Applications")
        ]
        let present = places.filter { place in Self.isFolder(place.2) }
        return .object([
            "home": .string(home),
            "places": .array(present.map { place in
                .object(["id": .string(place.0), "label": .string(place.1), "path": .string(place.2)])
            })
        ])
    }

    // A folder's own mode answers EACCES, and the system answers EPERM for a folder it has not given the app.
    private func list(_ folder: String) throws -> Value {
        do {
            return try .array(FolderListing.entries(folder))
        } catch let error as POSIXError where error.code == .EACCES || error.code == .EPERM {
            throw context.files.refuse("NOT_PERMITTED", FolderListing.message(error, folder))
        } catch let error as POSIXError {
            throw ModuleError(FolderListing.message(error, folder))
        }
    }

    // `folder` or `file` for what is at `file`, a link answering of what it points at; null for nothing there.
    private func exists(_ file: String?) -> Value {
        guard let file else { return .null }
        var status = stat()
        guard stat(file, &status) == 0 else { return .null }
        return .string(status.st_mode & S_IFMT == S_IFDIR ? "folder" : "file")
    }

    // Every key is answered, null where there is no icon, so the view stops asking. Drawn at scale 2, the icon is
    // sharp at the preview's 32 points as well as a row's 16.
    private func icons(_ wanted: Value?) -> Value {
        let files: [(String, Value)]
        switch wanted {
        case let .object(members)?:
            files = members.map { ($0.key, $0.value) }
        case let .array(values)?:
            files = values.enumerated().map { (String($0.offset), $0.element) }
        default:
            files = []
        }
        var answer: [String: Value] = [:]
        for (key, file) in files {
            let path = file.string ?? ""
            guard path.hasPrefix("/") else {
                answer[key] = .null
                continue
            }
            let icon = Picture.icon(NSWorkspace.shared.icon(forFile: path), points: Self.iconPoints)
            answer[key] = icon.map(Value.string) ?? .null
        }
        return .object(answer)
    }

    // Drawn in the file's own shape, at most `size` on a side; the kind's icon where none is drawn.
    private func thumbnail(_ file: String, _ size: Value?) async -> Value {
        let asked = size?.number ?? Double(size?.string ?? "") ?? 0
        let side = max(16, min(1024, asked.isNaN ? 0 : (asked + 0.5).rounded(.down)))
        let request = QLThumbnailGenerator.Request(
            fileAt: URL(fileURLWithPath: file),
            size: CGSize(width: side, height: side),
            scale: 1,
            representationTypes: .all
        )
        let key = ObjectIdentifier(request)
        drawing[key] = request
        defer { drawing[key] = nil }
        let drawn: String? = await withCheckedContinuation { continuation in
            Self.draw(request) { continuation.resume(returning: $0) }
        }
        return drawn.map(Value.string) ?? .null
    }

    // The whole set is replaced: a folder or a list of them. One that cannot be watched is left out of the answer.
    private func watch(_ given: Value?) throws -> Value {
        let folders: [Value]
        switch given {
        case let .array(values)?:
            folders = values
        case let value?:
            folders = [value]
        case nil:
            folders = []
        }
        let wanted = try folders.compactMap(\.string).filter { !$0.isEmpty }.map { try absolute($0) }
        let kept = Set(wanted)
        for watch in watches where !kept.contains(watch.folder) {
            watch.stop()
        }
        watches.removeAll { !kept.contains($0.folder) }
        for folder in wanted where !watches.contains(where: { $0.folder == folder }) {
            let watch = FolderWatch(folder) { [weak self] watch, ended in
                self?.heard(watch, ended: ended)
            }
            if let watch {
                watches.append(watch)
            }
        }
        return .array(watches.map { .string($0.folder) })
    }

    private func heard(_ watch: FolderWatch, ended: Bool) {
        guard watches.contains(where: { $0 === watch }) else { return }
        guard ended else {
            context.emit("changed", .string(watch.folder))
            return
        }
        watches.removeAll { $0 === watch }
        context.emit("unwatched", .string(watch.folder))
    }

    // False where the page shows no preview.
    private func quickLook(_ file: String, _ name: Value?) async -> Value {
        let title = name?.string ?? ""
        do {
            try await context.page.previewFile(file, title.isEmpty ? (file as NSString).lastPathComponent : title)
        } catch {
            return .bool(false)
        }
        previewing = true
        return .bool(true)
    }

    private func closeQuickLook() async {
        if previewing, (try? await context.page.isClosed()) == false {
            try? await context.page.closeFilePreview()
        }
        previewing = false
    }

    private func argument(_ args: [Value], _ index: Int) -> Value? {
        args.indices.contains(index) ? args[index] : nil
    }

    private func absolute(_ args: [Value], _ index: Int) throws -> String {
        try absolute(argument(args, index)?.string ?? "")
    }

    private func absolute(_ text: String) throws -> String {
        guard text.hasPrefix("/") else { throw ModuleError("not an absolute path: \(text)") }
        return text
    }

    // Answers on the generator's own queue.
    nonisolated private static func draw(
        _ request: QLThumbnailGenerator.Request,
        _ done: @escaping @Sendable (String?) -> Void
    ) {
        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { representation, _ in
            done(representation.flatMap { Picture.image($0.cgImage) })
        }
    }

    private static func isFolder(_ path: String) -> Bool {
        var status = stat()
        return stat(path, &status) == 0 && status.st_mode & S_IFMT == S_IFDIR
    }
}
