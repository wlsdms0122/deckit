//
//  Server.swift
//  DeckitServer
//
//  Created by JSilver on 10/20/26.
//

import Foundation
import Deck
import Deckit
import DeckitSystem

// What the core answers each message the driver sends, one at a time in the order they come: the wire on the core's
// API (`Core`).
final class Server {
    // MARK: - Property
    private let writer = JSONWriter()
    private let core = Core()

    // MARK: - Initializer
    // MARK: - Public
    // The response to a message, or nil for a notification.
    func respond(to message: Data) async -> Data? {
        let response: Response?
        do {
            response = await answer(try Request(JSONValue(data: message)))
        } catch let DecodingError.dataCorrupted(context) where context.codingPath.isEmpty {
            let error = ResponseError(code: .parseError, message: "not JSON: \(context.debugDescription)")
            response = .error(id: nil, error)
        } catch {
            response = .error(id: nil, ResponseError(code: .invalidRequest, message: "not a request: \(error)"))
        }

        return response.map(written)
    }

    // The response as a line, or, for a result that cannot be written, the error that says so: a request is always
    // answered.
    func written(_ response: Response) -> Data {
        do {
            return try writer.write(response)
        } catch {
            let failure = ResponseError(code: .internalError, message: "the answer could not be written: \(error)")
            return (try? writer.write(Response.error(id: response.id, failure))) ?? Data()
        }
    }

    // MARK: - Private
    private func answer(_ request: Request) async -> Response? {
        let outcome: Result<any Encodable & Sendable, ResponseError>
        do {
            outcome = .success(try await result(of: request))
        } catch let error as ResponseError {
            outcome = .failure(error)
        } catch let error as any Refusal {
            outcome = .failure(ResponseError(refusing: error))
        } catch let error as DecodingError {
            let message = "\(request.method) has no such params" + (error.place.map { place in " at \(place)" } ?? "")
            outcome = .failure(ResponseError(code: .invalidParams, message: message))
        } catch {
            outcome = .failure(ResponseError(code: .internalError, message: error.localizedDescription))
        }

        guard let id = request.id else { return nil }
        switch outcome {
        case let .success(result):
            return .result(id: id, result)

        case let .failure(error):
            return .error(id: id, error)
        }
    }

    // What the core answers `request` with. A method that answers nothing else answers true once it is done; one whose
    // answer may be none answers it as an optional value, never as nil.
    private func result(of request: Request) async throws -> any Encodable & Sendable {
        if request.method == "initialize" {
            guard await !core.initialized else {
                throw ResponseError(code: .invalidRequest, message: "the core is initialized once")
            }

            let params = try request.decodeParams(as: InitializeParams.self)
            return try await core.initialize(
                home: URL(filePath: params.home, directoryHint: .isDirectory),
                ship: params.ship,
                sources: params.sources.map { folder in URL(filePath: folder) },
                api: params.api,
                permissions: params.permissions,
                fields: params.fields
            )
        }

        guard await core.initialized else {
            throw ResponseError(code: .serverNotInitialized, message: "\(request.method) before initialize")
        }

        switch request.method {
        case "record/read":
            let params = try request.decodeParams(as: ModKeyParams.self)
            return try await core.readRecord(mod: params.mod, key: params.key) as any Encodable & Sendable

        case "record/write":
            let params = try request.decodeParams(as: WriteRecordParams.self)
            try await core.writeRecord(mod: params.mod, key: params.key, text: params.text)
            return true

        case "record/remove":
            let params = try request.decodeParams(as: ModKeyParams.self)
            try await core.removeRecord(mod: params.mod, key: params.key)
            return true

        case "record/keys":
            return try await core.recordKeys(mod: request.decodeParams(as: ModParams.self).mod)

        case "state/all":
            return try await core.allState()

        case "state/write":
            let params = try request.decodeParams(as: WriteStateParams.self)
            try await core.writeState(folder: params.folder, key: params.key, text: params.text)
            return true

        case "catalog/read":
            return try await core.readCatalog()

        case "catalog/interfaces":
            return try await core.interfaces()

        case "catalog/pin":
            let params = try request.decodeParams(as: PinCatalogParams.self)
            try await core.pin(params.interface, to: params.mod)
            return true

        case "catalog/read-file":
            let params = try request.decodeParams(as: ReadFileParams.self)
            return try await core.readFile(params.path, in: params.mod) as any Encodable & Sendable

        case "catalog/install-shipped":
            return try await core.installShipped()

        case "catalog/install":
            let params = try request.decodeParams(as: InstallModParams.self)
            return try await core.install(from: params.from, dryRun: params.dryRun)

        case "catalog/remove":
            return try await core.remove(request.decodeParams(as: RemoveModParams.self).id)

        case "storage/usage":
            return try await core.usage(request.decodeParams(as: ModParams.self).mod)

        case "erasure/erase":
            try await core.erase(request.decodeParams(as: ModParams.self).mod)
            return true

        case "erasure/uncleared":
            return try await core.uncleared()

        case "erasure/cleared":
            try await core.cleared(request.decodeParams(as: ModParams.self).mod)
            return true

        case "key/add":
            let principal = try request.decodeParams(as: PrincipalParams.self).principal
            try await core.addKey(request.decodeParams(as: AuthorizedKey.self), to: principal)
            return true

        case "key/remove":
            let params = try request.decodeParams(as: KeyParams.self)
            try await core.removeKey(data(params.key), scheme: params.scheme, of: params.principal)
            return true

        case "key/list":
            return try await core.keys(of: request.decodeParams(as: PrincipalParams.self).principal)

        case "user/add":
            try await core.addUser(request.decodeParams(as: User.self))
            return true

        case "user/remove":
            return try await core.removeUser(request.decodeParams(as: UserParams.self).id)

        case "user/list":
            return try await core.users()

        case "authentication/challenge":
            let params = try request.decodeParams(as: ChallengeParams.self)
            return try await core.challenge(
                transport: params.transport,
                nonce: data(params.nonce),
                binding: data(params.binding ?? "")
            )

        case "authentication/verify":
            let params = try request.decodeParams(as: VerifyParams.self)
            return try await core.verify(
                transport: params.transport,
                principal: params.principal,
                scheme: params.scheme,
                key: data(params.key),
                signature: data(params.signature)
            )

        case "authentication/close":
            try await core.close(transport: request.decodeParams(as: TransportParams.self).transport)
            return true

        case "seat/open-local":
            return try await core.openLocalSeat(for: request.decodeParams(as: UserParams.self).id)

        case "seat/answer":
            let params = try request.decodeParams(as: SeatAnswerParams.self)
            return try await core.answer(transport: params.transport, allow: params.allow)

        case "seat/list":
            return try await core.seats()

        case "seat/settings":
            let params = try request.decodeParams(as: SeatSettingsParams.self)
            return try await core.setSeatSettings(idleTime: params.idleTime, asking: params.asking)

        case "runner/reconnect":
            return try await core.reconnect()

        case "runner/start":
            return try await core.start()

        case "runner/load":
            return try await core.load(request.decodeParams(as: ModsParams.self).mods)

        case "runner/launch":
            let params = try request.decodeParams(as: LaunchParams.self)
            return try await core.launch(params.mod, by: params.by)

        case "runner/unload":
            return try await core.unload(request.decodeParams(as: ModsParams.self).mods)

        case "runner/quit":
            let params = try request.decodeParams(as: LaunchParams.self)
            return try await core.quit(params.mod, by: params.by)

        case "runner/started":
            let params = try request.decodeParams(as: StartedParams.self)
            return try await core.started(params.mod, run: params.run, contributions: params.contributions)

        case "runner/problem":
            let params = try request.decodeParams(as: RunProblemParams.self)
            return try await core.report(params.mod, run: params.run, problem: params.problem)

        case "runner/not-started":
            let params = try request.decodeParams(as: RunProblemParams.self)
            return try await core.notStarted(params.mod, run: params.run, problem: params.problem)

        case "runner/timed-out":
            let params = try request.decodeParams(as: RunParams.self)
            return try await core.timedOut(params.mod, run: params.run)

        case "runner/crash":
            let params = try request.decodeParams(as: RunProblemParams.self)
            return try await core.crashed(params.mod, run: params.run, problem: params.problem)

        case "runner/stopped":
            let params = try request.decodeParams(as: RunParams.self)
            return try await core.stopped(params.mod, run: params.run)

        case "connection/begin":
            let params = try request.decodeParams(as: LifecycleParams.self)
            return try await core.begin(params.mod, run: params.run, lifecycle: params.lifecycle)

        case "connection/end":
            let params = try request.decodeParams(as: LifecycleParams.self)
            return try await core.ended(params.mod, run: params.run, lifecycle: params.lifecycle)

        case "connection/reach":
            let params = try request.decodeParams(as: ReachParams.self)
            return try await core.reach(params.target, from: params.mod, run: params.run, lifecycle: params.lifecycle)

        case "connection/release":
            let params = try request.decodeParams(as: ReachParams.self)
            return try await core.release(params.target, from: params.mod, run: params.run, lifecycle: params.lifecycle)

        case "connection/refuse":
            try await core.refuse(request.decodeParams(as: ConnectionParams.self).connection)
            return true

        case "connection/route":
            let params = try request.decodeParams(as: MessageParams.self)
            return try await core.route(from: params.mod, run: params.run, connection: params.connection)

        case "event/listen":
            let params = try request.decodeParams(as: ListenParams.self)
            try await core.listen(params.mod, run: params.run, names: params.names)
            return true

        case "event/emit":
            let params = try request.decodeParams(as: EmitParams.self)
            return try await core.emit(params.name, from: params.mod, run: params.run)

        case "interface/contributions":
            let params = try request.decodeParams(as: ContributionsParams.self)
            return try await core.contributions(to: params.interface, for: params.mod)

        default:
            throw ResponseError(code: .methodNotFound, message: "no method \(request.method)")
        }
    }

    // The bytes `text` is in base64: none for text that is not, which is no nonce, no key and no signature.
    private func data(_ text: String) -> Data {
        Data(base64Encoded: text) ?? Data()
    }
}
