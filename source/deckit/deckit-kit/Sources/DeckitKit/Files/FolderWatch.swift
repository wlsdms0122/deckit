//
//  FolderWatch.swift
//  DeckitKit
//
//  Created by JSilver on 12/7/26.
//

import Foundation
import CoreServices

// A folder heard through the file system's events: `changed` a moment after the last of a burst of changes to it or
// to what is directly in it, and at once, its watch ended, when the folder itself goes.
@MainActor
public final class FolderWatch {
    // MARK: - Property
    private static let settle: Duration = .milliseconds(250)

    public let folder: String
    private let real: String
    private let changed: @MainActor (FolderWatch, _ ended: Bool) -> Void
    private var stream: FSEventStreamRef?
    private var timer: Task<Void, Never>?

    // MARK: - Initializer
    // None for a folder that is not there.
    public init?(_ folder: String, changed: @escaping @MainActor (FolderWatch, _ ended: Bool) -> Void) {
        var status = stat()
        guard stat(folder, &status) == 0, status.st_mode & S_IFMT == S_IFDIR,
              let resolved = realpath(folder, nil) else { return nil }
        self.folder = folder
        real = String(cString: resolved)
        free(resolved)
        self.changed = changed
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )
        let flags = kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagFileEvents
            | kFSEventStreamCreateFlagWatchRoot | kFSEventStreamCreateFlagNoDefer
        guard let stream = FSEventStreamCreate(
            nil,
            Self.heard,
            &context,
            [real] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.05,
            FSEventStreamCreateFlags(flags)
        ) else { return nil }
        self.stream = stream
        FSEventStreamSetDispatchQueue(stream, .main)
        FSEventStreamStart(stream)
    }

    // MARK: - Public
    public func stop() {
        timer?.cancel()
        timer = nil
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }

    // MARK: - Private
    private static let heard: FSEventStreamCallback = { _, info, count, paths, flags, _ in
        guard let info else { return }
        let watch = Unmanaged<FolderWatch>.fromOpaque(info).takeUnretainedValue()
        let paths = unsafeBitCast(paths, to: NSArray.self) as? [String] ?? []
        let flags = (0..<count).map { flags[$0] }
        MainActor.assumeIsolated {
            watch.heard(paths, flags)
        }
    }

    private func heard(_ paths: [String], _ flags: [FSEventStreamEventFlags]) {
        guard stream != nil else { return }
        if flags.contains(where: { $0 & FSEventStreamEventFlags(kFSEventStreamEventFlagRootChanged) != 0 }) {
            stop()
            changed(self, true)
            return
        }
        let inside = paths.contains { path in
            let path = path.hasSuffix("/") ? String(path.dropLast()) : path
            return path == real || (path as NSString).deletingLastPathComponent == real
        }
        guard inside else { return }
        timer?.cancel()
        timer = Task { [weak self] in
            try? await Task.sleep(for: Self.settle)
            guard let self, !Task.isCancelled else { return }
            changed(self, false)
        }
    }
}
