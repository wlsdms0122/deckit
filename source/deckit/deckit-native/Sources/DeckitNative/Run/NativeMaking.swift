//
//  NativeMaking.swift
//  DeckitNative
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import Deckit
import DeckitSystem

// Makes the page of a mod whose manifest says `native = true` a process: its main names an executable in its folder,
// and it asks for system.main-process, or its page does not load, saying why. Every other mod's page `maker` makes.
@MainActor
public final class NativeMaking: PageMaker {
    // MARK: - Property
    // The manifest field the native layer defines.
    public static let field = "native"
    // The environment value that asks for the `layer` carrier: `layer`; any other, or none, is `frames`.
    public static let carrierSwitch = "DECKIT_CARRIER"

    private let maker: any PageMaker
    private let passage: Passage
    private let grace: Duration
    private let layered: Bool
    private let log: @Sendable (_ name: String, _ line: String) -> Void
    private var alive: [String: [NativeProcess]] = [:] // mod id -> each process of its pages not yet reaped

    // MARK: - Initializer
    // `grace` is the time a process's group has between `SIGTERM` and `SIGKILL`; `layered`, whether each process is
    // given the `layer` carrier where its classes are found.
    public init(
        maker: any PageMaker,
        passage: Passage,
        grace: Duration = .seconds(1),
        layered: Bool = ProcessInfo.processInfo.environment[NativeMaking.carrierSwitch] == Layers.name,
        log: @escaping @Sendable (_ name: String, _ line: String) -> Void
    ) {
        self.maker = maker
        self.passage = passage
        self.grace = grace
        self.layered = layered
        self.log = log
    }

    // MARK: - Public
    public func page(for mod: Mod) -> any Page {
        guard mod.manifest.fields[JSONName(Self.field)] == .bool(true) else { return maker.page(for: mod) }
        let id = mod.manifest.id
        let passage = passage
        let page = NativePage(
            executable: Self.executable(of: mod),
            name: id,
            grace: grace,
            layered: layered,
            sync: { name in passage.answersSync(name) },
            spawned: { [weak self] process in self?.keep(process, of: id) },
            log: log
        )
        return page
    }

    // Every process left ended with its group; returns once each has been reaped.
    public func endAll() async {
        let left = Array(alive.values.joined())
        for process in left {
            process.close()
            process.end(grace: grace)
        }
        for process in left { _ = await process.exited() }
    }

    // Each process of the mod's not yet reaped.
    func processes(_ mod: String) -> [pid_t] {
        (alive[mod] ?? []).map(\.id)
    }

    // MARK: - Private
    private func keep(_ process: NativeProcess, of mod: String) {
        alive[mod, default: []].append(process)
        Task { [weak self] in
            _ = await process.exited()
            self?.alive[mod]?.removeAll { $0 === process }
        }
    }

    // The executable the mod's main names in its folder, links followed, or why it runs none.
    private static func executable(of mod: Mod) -> Result<String, CallError> {
        guard mod.manifest.permissions.contains(where: { $0.id == MainProcess.permission.id }) else {
            return .failure(CallError("a native mod runs only with \(MainProcess.permission.id)"))
        }
        let main = mod.manifest.main ?? ""
        let root = mod.folder.resolvingSymlinksInPath().path(percentEncoded: false)
        let prefix = root.hasSuffix("/") ? root : root + "/"
        let file = mod.folder.appending(path: main).resolvingSymlinksInPath().path(percentEncoded: false)
        var directory: ObjCBool = false
        guard file.hasPrefix(prefix),
              FileManager.default.fileExists(atPath: file, isDirectory: &directory),
              !directory.boolValue,
              FileManager.default.isExecutableFile(atPath: file)
        else { return .failure(CallError("\(main) is no executable in the mod's folder")) }
        return .success(file)
    }
}
