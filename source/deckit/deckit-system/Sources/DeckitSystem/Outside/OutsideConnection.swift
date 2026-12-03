//
//  OutsideConnection.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import DeckitWire

// A transport connection from outside as the page of the run it hosts, known to the core by its `name`. `initialize`
// first, once, then `authenticate`, then what a run asks, each method held to its channel's fields and carried to the
// listener as a page's message; what main tells and asks it is sent to the party by the method of its channel.
@MainActor
final class OutsideConnection: Page {
    private enum State {
        case opened
        case challenged
        case verifying
        case bound
        case closed
    }

    // A refusal of the wire itself, by its JSON-RPC code.
    private struct WireRefusal: Error {
        let code: Int
        let message: String
    }

    // What fails of a proof: the transport connection closes once it is answered.
    private struct Closing: Error {
        let error: any Error
    }

    // MARK: - Property
    weak var listener: (any PageListener)?
    var isGone: Bool { state == .closed }

    let name: String
    private let connection: any TransportConnection
    private let core: Core
    private let runner: Runner
    private let seats: Seats
    private var state = State.opened
    // The number of the run it hosts, once bound.
    private var run: Int?
    // Told once, as it closed.
    private var ends: [() -> Void] = []
    // The id of what the party was asked -> main's question, its channel and id.
    private var asked: [Int: (channel: String, id: JSONValue)] = [:]
    private var questions = 0

    // MARK: - Initializer
    init(name: String, connection: any TransportConnection, core: Core, runner: Runner, seats: Seats) {
        self.name = name
        self.connection = connection
        self.core = core
        self.runner = runner
        self.seats = seats
    }

    // MARK: - Lifecycle
    func load() {}

    // What main tells the run it hosts, and asks it: a question is a request, answered by its response.
    func tell(_ message: JSONValue) {
        let members = message.members ?? [:]
        let channel = members["channel"]?.text ?? ""
        let method = OutsideWire.told[channel]
        guard let id = members["id"] else {
            if let method { send(["method": .string(method), "params": members["payload"] ?? .null]) }
            return
        }
        guard let method else {
            let error: JSONValue = .object(["message": .string("\(channel) is not asked outside")])
            listener?.page(self, told: .object(["channel": .string(channel), "id": id, "error": error]))
            return
        }
        questions += 1
        asked[questions] = (channel, id)
        send([
            "id": .number(Double(questions)),
            "method": .string(method),
            "params": members["payload"] ?? .null
        ])
    }

    func close() {
        connection.close()
    }

    // MARK: - Public
    // A line the party sent: one that is not a JSON object closes the transport connection.
    func receive(_ line: String) {
        guard let message = try? JSONValue(data: Data(line.utf8)), let members = message.members else {
            return connection.close()
        }
        guard let method = members["method"]?.text else { return answered(members) }
        let id = members["id"] ?? .null
        let params = members["params"] ?? .object([:])
        Task { [weak self] in
            guard let self else { return }
            do {
                let result = try await respond(method, params)
                if id != .null { send(["id": id, "result": result]) }
            } catch {
                if id != .null { send(["id": id, "error": fault(error)]) }
                if error is Closing { connection.close() }
            }
        }
    }

    // The transport connection closed.
    func end() {
        state = .closed
        let (core, name) = (core, name)
        Task { try? await core.close(transport: name) }
        for listener in ends { listener() }
        ends = []
        listener?.page(self, ended: .destroyed)
    }

    // MARK: - Private
    // Whatever fails of the proof is one refusal, which tells nothing of the principal, and the transport connection
    // closes. A party whose admission waits for an answer is told `attach/asking` once, and `authenticate` answers
    // once it has one.
    private func respond(_ method: String, _ params: JSONValue) async throws -> JSONValue {
        let proof = params.members ?? [:]
        if state == .opened && method == "initialize" {
            let version = OutsideWire.version
            guard proof["protocol"] == .number(Double(version)) else {
                throw WireRefusal(code: OutsideWire.Code.invalidRequest, message: "protocol \(version) is spoken")
            }
            let nonce = Data(base64Encoded: proof["nonce"]?.text ?? "") ?? Data()
            let answer = try await core.challenge(transport: name, nonce: nonce, binding: Data())
            state = .challenged
            return .object([
                "protocol": .number(Double(version)),
                "challenge": .string(answer.challenge),
                "schemes": .array(answer.schemes.map(JSONValue.string))
            ])
        }
        if method == "initialize" {
            let message = "a transport connection is initialized once"
            throw WireRefusal(code: OutsideWire.Code.invalidRequest, message: message)
        }
        if state == .challenged && method == "authenticate" { return try await authenticate(proof) }
        guard state == .bound else {
            throw WireRefusal(code: OutsideWire.Code.notInitialized, message: "\(method) before authenticate")
        }
        guard let declared = OutsideWire.asked[method] else {
            throw WireRefusal(code: OutsideWire.Code.methodNotFound, message: "no method \(method)")
        }

        return try await carry(params, as: method, declared)
    }

    // What a party asks is held to the method's fields here, under the method's name, as a page's own code holds what
    // it is handed before it asks: no party is answered in a channel's name, and what is only told main is held as
    // what main answers is. A field main adds is none of the method's.
    private func carry(
        _ params: JSONValue,
        as method: String,
        _ declared: OutsideWire.Method
    ) async throws -> JSONValue {
        var added = declared.adding
        if declared.run { added["run"] = .number(Double(run ?? 0)) }
        let channel = declared.channel
        let own = Channel(
            name: method,
            to: .main,
            fields: channel.fields.filter { field in added[JSONName(field.name)] == nil },
            reply: channel.reply,
            sync: channel.sync,
            guard: nil
        )
        if let problem = own.problem(of: params) { throw CallError(problem, kind: "INVALID_ARGUMENT", stage: "call") }
        let payload = JSONValue.object((params.members ?? [:]).merging(added) { _, added in added })
        let message = JSONValue.object(["channel": .string(channel.name), "payload": payload])
        guard channel.reply else {
            listener?.page(self, told: message)
            return .bool(true)
        }
        let answer = await listener?.page(self, asked: message, sync: channel.sync) ?? .null
        if let error = answer.members?["error"], error != .null { throw CallError(error) }

        return answer.members?["value"] ?? .null
    }

    private func authenticate(_ proof: [JSONName: JSONValue]) async throws -> JSONValue {
        state = .verifying
        do {
            let admitted = try await seats.admit(
                SeatProof(
                    transport: name,
                    principal: proof["principal"]?.text ?? "",
                    scheme: proof["scheme"]?.text ?? "",
                    key: Data(base64Encoded: proof["key"]?.text ?? "") ?? Data(),
                    signature: Data(base64Encoded: proof["signature"]?.text ?? "") ?? Data()
                ),
                asking: { [weak self] in self?.send(["method": .string(OutsideWire.asking)]) },
                whenEnds: { [weak self] listener in self?.ends.append(listener) }
            )
            let job = admitted.effects.lazy.compactMap { answer -> Job? in
                guard case let .open(job) = answer.effect, job.host == .transport(self.name) else { return nil }
                return job
            }.first
            guard let job else { throw CallError("no run was opened", kind: "REFUSED", stage: "call") }
            let run = admitted.effects.lazy.compactMap { answer -> Int? in
                guard case let .tell(.willLaunch, run) = answer.effect, run.principal == job.principal else {
                    return nil
                }
                return run.number
            }.first
            self.run = run
            state = .bound
            connection.limit(OutsideWire.limitAfter)
            let seat = admitted.seat
            return .object([
                "principal": .string(job.principal),
                "run": run.map { number in .number(Double(number)) } ?? .null,
                "permissions": .array(job.permissions.map(JSONValue.string)),
                "end": .number(runner.timeout.end),
                "seat": .object([
                    "id": .string(seat.id),
                    "user": .object(["id": .string(seat.user.id), "name": .string(seat.user.name)]),
                    "local": .bool(seat.local)
                ])
            ])
        } catch {
            throw Closing(error: error)
        }
    }

    // What answers the party for `error`: its code, its message and, for a refusal of a kind, its stage and kind.
    private func fault(_ error: any Error) -> JSONValue {
        let error = (error as? Closing)?.error ?? error
        if let refusal = error as? WireRefusal {
            return .object(["code": .number(Double(refusal.code)), "message": .string(refusal.message)])
        }
        let refused = CallError(error)
        var fault: [JSONName: JSONValue] = [
            "code": .number(Double(OutsideWire.Code.failed)),
            "message": .string(refused.message)
        ]
        if let kind = refused.kind {
            fault["data"] = .object(["stage": .string(refused.stage ?? "call"), "kind": .string(kind)])
        }

        return .object(fault)
    }

    // The party's response to what it was asked, put back as the answer to main's question.
    private func answered(_ response: [JSONName: JSONValue]) {
        guard let id = response["id"]?.number.map(Int.init), let question = asked.removeValue(forKey: id) else {
            return
        }
        var message: [JSONName: JSONValue] = ["channel": .string(question.channel), "id": question.id]
        if let error = response["error"]?.members {
            let data = error["data"]?.members ?? [:]
            message["error"] = .object([
                "message": .string(error["message"]?.text ?? ""),
                "kind": data["kind"] ?? .null,
                "stage": data["stage"] ?? .null
            ])
        } else {
            message["value"] = response["result"] ?? .null
        }
        listener?.page(self, told: .object(message))
    }

    private func send(_ message: [JSONName: JSONValue]) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .withoutEscapingSlashes
        var message = message
        message["jsonrpc"] = .string("2.0")
        guard let data = try? encoder.encode(JSONValue.object(message)) else { return }
        connection.send(String(decoding: data, as: UTF8.self))
    }
}
