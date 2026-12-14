//
//  NotesWatch.swift
//  NotesFolder
//
//  Created by JSilver on 12/14/26.
//

import Foundation

// The notes folder heard through the file system's events, every depth of it: `changed` a moment after the last of a
// burst, with the paths relative to the folder that changed, those with a hidden part left out.
@MainActor
final class NotesWatch {
    // MARK: - Property
    private static let settle: Duration = .milliseconds(250)

    private let root: String
    private let changed: @MainActor (Set<String>) -> Void
    private var stream: FSEventStreamRef?
    private var timer: Task<Void, Never>?
    private var pending: Set<String> = []

    // MARK: - Initializer
    // `root` is a real path.
    init?(_ root: String, changed: @escaping @MainActor (Set<String>) -> Void) {
        self.root = root
        self.changed = changed
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )
        let flags = kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagFileEvents
            | kFSEventStreamCreateFlagNoDefer
        guard let stream = FSEventStreamCreate(
            nil,
            Self.heard,
            &context,
            [root] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.05,
            FSEventStreamCreateFlags(flags)
        ) else { return nil }
        self.stream = stream
        FSEventStreamSetDispatchQueue(stream, .main)
        FSEventStreamStart(stream)
    }

    // MARK: - Public
    func stop() {
        timer?.cancel()
        timer = nil
        pending = []
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }

    // MARK: - Private
    private static let heard: FSEventStreamCallback = { _, info, _, paths, _, _ in
        guard let info else { return }
        let watch = Unmanaged<NotesWatch>.fromOpaque(info).takeUnretainedValue()
        let paths = unsafeBitCast(paths, to: NSArray.self) as? [String] ?? []
        MainActor.assumeIsolated {
            watch.heard(paths)
        }
    }

    private func heard(_ paths: [String]) {
        guard stream != nil else { return }
        let relative = paths.compactMap { path -> String? in
            let path = path.hasSuffix("/") ? String(path.dropLast()) : path
            guard path.hasPrefix(root + "/") else { return nil }
            let inside = String(path.dropFirst(root.count + 1))
            return inside.split(separator: "/").allSatisfy { NoteName.isVisible(String($0)) } ? inside : nil
        }
        guard !relative.isEmpty else { return }
        pending.formUnion(relative)
        timer?.cancel()
        timer = Task { [weak self] in
            try? await Task.sleep(for: Self.settle)
            guard let self, !Task.isCancelled else { return }
            let paths = pending
            pending = []
            changed(paths)
        }
    }
}
