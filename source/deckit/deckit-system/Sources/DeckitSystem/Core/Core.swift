//
//  Core.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import Deckit

// Deck and Deckit, held on one queue of their own: each call is answered in the order asked, off its caller's thread,
// and the core never waits on a caller. Deckit exists from `initialize` on. A call that answers nothing returns once
// it is done; a refusal is thrown as it is (`Refusal`, with its `kind` and `stage`).
public actor Core {
    // MARK: - Property
    private let queue = DispatchSerialQueue(label: "deckit.core")
    private var deckit: Deckit?

    public nonisolated var unownedExecutor: UnownedSerialExecutor {
        queue.asUnownedSerialExecutor()
    }

    // Whether deckit exists: `initialize` was answered.
    public var initialized: Bool {
        deckit != nil
    }

    // MARK: - Initializer
    public init() {}

    // MARK: - Public
    // Deckit in `home`, its folder, with the mods the app ships (`ship`), the folders of mods read in place
    // (`sources`), the mod contract the mods are run with (`api`), and the permissions and manifest fields the layers
    // above define. Answers where deck keeps the mods and their data, a run's times and the seats' settings.
    public func initialize(
        home: URL,
        ship: [ShippedMod],
        sources: [URL],
        api: Version,
        permissions: [Permission],
        fields: [String]
    ) throws -> InitializeResult {
        guard deckit == nil else { throw CoreError.initializedTwice }

        let deckit = try Deckit(
            home: home,
            ship: ship,
            sources: sources,
            api: api,
            permissions: permissions,
            fields: fields
        )
        self.deckit = deckit

        return InitializeResult(
            mods: deckit.catalog.folder,
            data: deckit.deck.dataFolder.folder,
            timeout: deckit.timeout,
            seats: try deckit.seatSettings()
        )
    }

    // Records.
    public func readRecord(mod: String, key: String) throws -> String? {
        try current().deck.records.read(principal: mod, key: key)
    }

    public func writeRecord(mod: String, key: String, text: String) throws {
        try current().deck.records.write(principal: mod, key: key, text: text)
    }

    public func removeRecord(mod: String, key: String) throws {
        try current().deck.records.remove(principal: mod, key: key)
    }

    public func recordKeys(mod: String) throws -> [String] {
        try current().deck.records.keys(principal: mod)
    }

    // The state.
    public func allState() throws -> [StateEntry] {
        try current().state.all()
    }

    public func writeState(folder: String?, key: String, text: String) throws {
        try current().state.write(folder: folder, key: key, text: text)
    }

    // The catalog.
    public func readCatalog() throws -> [Mod] {
        try current().readCatalog()
    }

    // The mods as the catalog was last read, whether they load or not.
    public func lastRead() throws -> [Mod] {
        try current().catalog.lastRead
    }

    public func interfaces() throws -> [InterfaceQueue] {
        try current().catalog.interfaces
    }

    public func pin(_ interface: String, to mod: String?) throws {
        try current().catalog.pin(interface, to: mod)
    }

    // The text of the file at `path` in `mod`'s folder, or nil for none, or one a link takes outside it.
    public func readFile(_ path: String, in mod: String) throws -> String? {
        try current().catalog.text(of: path, in: mod)
    }

    public func installShipped() throws -> [InstallReport] {
        try current().catalog.installShipped()
    }

    // The mod in the folder `path` names, refused as no mod where it is not an absolute path.
    public func install(from path: String, dryRun: Bool) throws -> Installation {
        let deckit = try current()
        guard path.hasPrefix("/") else { throw ModFolderError.notLoadable("\(path) is no absolute path") }

        return try deckit.catalog.install(from: URL(filePath: path), dryRun: dryRun)
    }

    public func remove(_ mod: String) throws -> Bool {
        try current().catalog.remove(mod)
    }

    public func usage(_ mod: String) throws -> StorageUsage {
        try current().usage(mod)
    }

    // Erasure.
    public func erase(_ mod: String) throws {
        try current().deck.erasure.erase(principal: mod)
    }

    public func uncleared() throws -> [String] {
        try current().deck.erasure.uncleared()
    }

    public func cleared(_ mod: String) throws {
        try current().deck.erasure.cleared(principal: mod)
    }

    // The keys that may authenticate as a principal.
    public func addKey(_ key: AuthorizedKey, to principal: String) throws {
        try current().deck.keys.authorize(principal: principal, key: key)
    }

    public func removeKey(_ key: Data, scheme: SignatureScheme, of principal: String) throws {
        try current().deck.keys.revoke(principal: principal, scheme: scheme, key: key)
    }

    public func keys(of principal: String) throws -> [AuthorizedKey] {
        try current().deck.keys.keys(of: principal)
    }

    // Users.
    public func addUser(_ user: User) throws {
        try current().addUser(user.id, name: user.name)
    }

    public func removeUser(_ id: String) throws -> [EffectAnswer] {
        let deckit = try current()
        return answered(try deckit.removeUser(id), by: deckit)
    }

    public func users() throws -> [User] {
        try current().users.all()
    }

    // Authentication, over a transport.
    public func challenge(transport: String, nonce: Data, binding: Data) throws -> ChallengeResult {
        let deck = try current().deck
        let challenge = try deck.authentication.challenge(transport: transport, nonce: nonce, binding: binding)
        return ChallengeResult(
            challenge: challenge.base64EncodedString(),
            schemes: deck.authentication.schemes.map(\.rawValue)
        )
    }

    public func verify(
        transport: String,
        principal: String,
        scheme: String,
        key: Data,
        signature: Data
    ) throws -> AdmissionAnswer {
        let deckit = try current()
        let admission = try deckit.admit(
            transport: transport,
            principal: principal,
            scheme: scheme,
            key: key,
            signature: signature
        )
        return AdmissionAnswer(admission, of: deckit)
    }

    public func close(transport: String) throws {
        try current().close(transport: transport)
    }

    // Seats.
    public func openLocalSeat(for user: String) throws -> Seat {
        try current().openLocalSeat(for: user)
    }

    public func answer(transport: String, allow: Bool) throws -> AdmissionAnswer {
        let deckit = try current()
        return AdmissionAnswer(try deckit.answer(transport: transport, allow: allow), of: deckit)
    }

    public func seats() throws -> [Seat] {
        try current().seats.all
    }

    public func setSeatSettings(idleTime: TimeInterval?, asking: Bool?) throws -> SeatSettings {
        try current().setSeatSettings(idleTime: idleTime, asking: asking)
    }

    // The runner.
    public func reconnect() throws -> [EffectAnswer] {
        try effects { deckit in try deckit.reconnect() }
    }

    public func start() throws -> [EffectAnswer] {
        try effects { deckit in try deckit.start() }
    }

    public func load(_ mods: [String]) throws -> [EffectAnswer] {
        try effects { deckit in try deckit.load(mods) }
    }

    public func launch(_ mod: String, by asker: String?) throws -> [EffectAnswer] {
        try effects { deckit in try deckit.launch(mod, by: asker) }
    }

    public func unload(_ mods: [String]) throws -> [EffectAnswer] {
        try effects { deckit in try deckit.unload(mods) }
    }

    public func quit(_ mod: String, by asker: String?) throws -> [EffectAnswer] {
        try effects { deckit in try deckit.quit(mod, by: asker) }
    }

    public func started(_ mod: String, run: Int, contributions: Contribution) throws -> [EffectAnswer] {
        try effects { deckit in try deckit.started(mod, run: run, contributions: contributions) }
    }

    public func report(_ mod: String, run: Int, problem: String) throws -> [EffectAnswer] {
        try effects { deckit in try deckit.report(mod, run: run, problem: problem) }
    }

    public func notStarted(_ mod: String, run: Int, problem: String) throws -> [EffectAnswer] {
        try effects { deckit in try deckit.notStarted(mod, run: run, problem: problem) }
    }

    public func timedOut(_ mod: String, run: Int) throws -> [EffectAnswer] {
        try effects { deckit in try deckit.timedOut(mod, run: run) }
    }

    public func crashed(_ mod: String, run: Int, problem: String) throws -> [EffectAnswer] {
        try effects { deckit in try deckit.crashed(mod, run: run, problem: problem) }
    }

    public func stopped(_ mod: String, run: Int) throws -> [EffectAnswer] {
        try effects { deckit in try deckit.stopped(mod, run: run) }
    }

    // Connections.
    public func begin(_ mod: String, run: Int, lifecycle: Int) throws -> [Connection] {
        try current().deck.connections.begin(principal: mod, run: run, lifecycle: lifecycle)
    }

    public func ended(_ mod: String, run: Int, lifecycle: Int) throws -> [EffectAnswer] {
        try effects { deckit in try deckit.ended(mod, run: run, lifecycle: lifecycle) }
    }

    public func reach(_ target: String, from mod: String, run: Int, lifecycle: Int) throws -> [EffectAnswer] {
        try effects { deckit in try deckit.reach(target, from: mod, run: run, lifecycle: lifecycle) }
    }

    public func release(_ target: String, from mod: String, run: Int, lifecycle: Int) throws -> [EffectAnswer] {
        try effects { deckit in try deckit.release(target, from: mod, run: run, lifecycle: lifecycle) }
    }

    public func refuse(_ connection: Int) throws {
        try current().deck.connections.refuse(connection)
    }

    public func route(from mod: String, run: Int, connection: Int) throws -> Endpoint {
        try current().deck.connections.route(from: mod, run: run, connection: connection)
    }

    // Events.
    public func listen(_ mod: String, run: Int, names: [String]) throws {
        try current().deck.events.listen(principal: mod, run: run, names: names)
    }

    public func emit(_ name: String, from mod: String, run: Int) throws -> EventDelivery {
        try current().deck.events.emit(principal: mod, run: run, name: name)
    }

    // What the mods declare to `interface`, as `mod`, its owner, is handed it.
    public func contributions(to interface: String, for mod: String) throws -> [Declaration] {
        try current().catalog.declarations(to: interface, for: mod)
    }

    // MARK: - Private
    private func current() throws -> Deckit {
        guard let deckit else { throw CoreError.notInitialized }

        return deckit
    }

    private func effects(_ body: (Deckit) throws -> [Effect]) throws -> [EffectAnswer] {
        let deckit = try current()
        return answered(try body(deckit), by: deckit)
    }

    private func answered(_ effects: [Effect], by deckit: Deckit) -> [EffectAnswer] {
        effects.map { effect in EffectAnswer(effect, of: deckit) }
    }
}
