//
//  SurfaceFilesDrops.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import Foundation

// The views of a surface's content that take files dropped on them, from its top left, told each time they change. A
// drag of files the shell carries over the surface is over the innermost of them holding its point, the smallest, of
// those the same size the last listed; that one is told it targeted as the drag comes over it and leaves, and takes
// the files dropped there.
@MainActor
final class SurfaceFilesDrops {
    // MARK: - Property
    var targets: [FilesDropTarget] = []
    private var over: FilesDropTarget?

    // MARK: - Public
    // A drag of files at `point`, from the top left of the content, or gone from the surface where `point` is nil.
    func drag(at point: CGPoint?) {
        let now = point.flatMap(target(at:))
        guard now?.id != over?.id else { return }
        over?.targeted(false)
        over = now
        now?.targeted(true)
    }

    // The files at `paths` dropped at `point`: the drag ends, and the target there takes them. Whether one took them.
    func drop(_ paths: [String], at point: CGPoint) -> Bool {
        drag(at: nil)
        guard !paths.isEmpty, let taker = target(at: point) else { return false }
        taker.dropped(paths)
        return true
    }

    // MARK: - Private
    private func target(at point: CGPoint) -> FilesDropTarget? {
        let holding = targets.filter { $0.frame.contains(point) }
        return holding.reversed().min { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
    }
}
