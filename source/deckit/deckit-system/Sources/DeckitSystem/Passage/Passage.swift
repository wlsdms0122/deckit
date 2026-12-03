//
//  Passage.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import DeckitWire

// The channels between main and a page, main's side. A page runs code main does not trust, so what it sends is held to
// the envelope, then to its channel's guard by the mod the page runs, then to the channel's fields; nothing else
// checks. What main answers crosses as `{ value }` or `{ error }`, an error with its kind and stage. A service of
// deckit's declares its channels as it is made: they are deckit's own, and no layer's (`layerChannels`).
@MainActor
public final class Passage: PageListener {
    // MARK: - Property
    public typealias Answer = @MainActor ([JSONName: JSONValue], any Page) async throws -> JSONValue
    public typealias Listener = @MainActor ([JSONName: JSONValue], any Page) -> Void

    private let identity: Identity
    private let log: Log
    private var answers: [String: (channel: Channel, answer: Answer)] = [:]
    private var listeners: [String: (channel: Channel, heard: [Listener])] = [:]
    private var questions: [Int: Question] = [:]
    private var sequence = 0
    // The names of the channels deckit's services declared.
    private var own: Set<String> = []

    // What a layer on deckit binds its own channels with.
    public var layerChannels: LayerChannels { LayerChannels(passage: self) }

    // MARK: - Initializer
    public init(identity: Identity, log: Log) {
        self.identity = identity
        self.log = log
    }

    // MARK: - Lifecycle
    public func page(_ page: any Page, told message: JSONValue) {
        if message.members?["id"] != nil { return answered(message, by: page) }
        if let problem = Envelope.told.problem(of: message) { return log.error("refused: \(problem)") }
        let name = message.members?["channel"]?.text ?? ""
        let payload = message.members?["payload"] ?? .null
        guard let entry = listeners[name] else { return log.error("refused: \(name) is not told to main") }
        let refused = guardRefusal(entry.channel, payload, from: page)?.message ?? entry.channel.problem(of: payload)
        if let problem = refused {
            return log.error("refused: \(problem)")
        }
        for listener in entry.heard { listener(payload.members ?? [:], page) }
    }

    // Refused when the message is not what carries a question, the channel is none main answers, it is asked sync or
    // not otherwise than declared, its guard does not let the page make the call, or the payload is not its fields'.
    public func page(_ page: any Page, asked message: JSONValue, sync: Bool) async -> JSONValue {
        if let problem = (sync ? Envelope.askedSync : Envelope.asked).problem(of: message) {
            return refusal(.refused(problem))
        }
        let name = message.members?["channel"]?.text ?? ""
        let payload = message.members?["payload"] ?? .null
        guard let entry = answers[name] else { return refusal(CallError("\(name) is not answered")) }
        if entry.channel.sync != sync {
            return refusal(.refused("\(name) is \(entry.channel.sync ? "" : "not ")asked sync"))
        }
        if let refused = guardRefusal(entry.channel, payload, from: page) { return refusal(refused) }
        if let problem = entry.channel.problem(of: payload) { return refusal(.refused(problem)) }
        do {
            return .object(["value": try await entry.answer(payload.members ?? [:], page)])
        } catch {
            return refusal(CallError(error))
        }
    }

    public func page(_ page: any Page, ended ending: PageEnding) {
        if ending.endsDocument { settleAll(of: ObjectIdentifier(page)) }
        identity.end(page, ending: ending)
    }

    // MARK: - Public
    // `channels` are deckit's own, both ways, from now on: only deckit answers, hears, tells and asks on them.
    public func declare(_ channels: [Channel]) {
        own.formUnion(channels.map(\.name))
    }

    // What answers `channel`, a page's question, once: a second answer could not be told apart.
    public func answer(
        _ channel: Channel,
        with answer: @escaping Answer
    ) {
        declared(channel)
        bind(channel, answer)
    }

    // `listener` hears what pages tell on `channel`.
    public func hear(_ channel: Channel, with listener: @escaping Listener) {
        declared(channel)
        bind(channel, listener)
    }

    // Whether `name` is a channel main answers asked sync.
    public func answersSync(_ name: String) -> Bool {
        answers[name]?.channel.sync ?? false
    }

    public func tell(_ page: any Page, on channel: Channel, _ payload: JSONValue = .object([:])) {
        declared(channel)
        send(page, on: channel, payload)
    }

    // `page`'s answer to `channel`, or a refusal once it cannot answer: it is gone, its document ended, or `timeout`
    // ran out.
    public func ask(
        _ page: any Page,
        on channel: Channel,
        _ payload: JSONValue = .object([:]),
        timeout: TimeInterval? = nil
    ) async throws -> JSONValue {
        declared(channel)
        return try await question(page, on: channel, payload, timeout: timeout)
    }

    // Whether `channel` is deckit's own.
    func owns(_ channel: Channel) -> Bool {
        own.contains(channel.name)
    }

    func bind(_ channel: Channel, _ answer: @escaping Answer) {
        precondition(channel.to == .main && channel.reply, "\(channel.name) is no question to main")
        precondition(answers[channel.name] == nil, "\(channel.name) is answered already")
        answers[channel.name] = (channel, answer)
    }

    func bind(_ channel: Channel, _ listener: @escaping Listener) {
        precondition(channel.to == .main && !channel.reply, "\(channel.name) is not told to main")
        listeners[channel.name, default: (channel, [])].heard.append(listener)
    }

    func send(_ page: any Page, on channel: Channel, _ payload: JSONValue) {
        page.tell(.object(["channel": .string(channel.name), "payload": payload]))
    }

    func question(
        _ page: any Page,
        on channel: Channel,
        _ payload: JSONValue = .object([:]),
        timeout: TimeInterval? = nil
    ) async throws -> JSONValue {
        guard !page.isGone else { throw CallError("\(channel.name): the page is gone") }
        sequence += 1
        let id = sequence

        return try await withCheckedThrowingContinuation { continuation in
            let timer = timeout.map { seconds in
                Task { [weak self] in
                    try? await Task.sleep(for: .seconds(seconds))
                    self?.settle(id, with: .failure(CallError("\(channel.name): no answer")))
                }
            }
            questions[id] = Question(
                channel: channel.name,
                page: ObjectIdentifier(page),
                answer: continuation,
                timer: timer
            )
            page.tell(.object([
                "channel": .string(channel.name),
                "id": .number(Double(id)),
                "payload": payload,
                "timeout": .number((timeout ?? 0) * 1000)
            ]))
        }
    }

    // MARK: - Private
    private func declared(_ channel: Channel) {
        precondition(owns(channel), "\(channel.name) is not declared")
    }

    // A page's answer counts only from the page that was asked.
    private func answered(_ message: JSONValue, by page: any Page) {
        guard Envelope.answer.problem(of: message) == nil, let members = message.members,
            let id = members["id"]?.number.map(Int.init),
            let question = questions[id],
            question.channel == members["channel"]?.text,
            question.page == ObjectIdentifier(page)
        else {
            return
        }
        if let error = members["error"], error != .null {
            settle(id, with: .failure(CallError(error)))
        } else {
            settle(id, with: .success(members["value"] ?? .null))
        }
    }

    // Why the channel's guard does not let `page` make the call: REFUSED for a page that runs no mod unless any page
    // may, NOT_PERMITTED for a mod not granted the permission the guard holds the call to.
    private func guardRefusal(_ channel: Channel, _ payload: JSONValue, from page: any Page) -> CallError? {
        if channel.guard == .anyPage { return nil }
        guard let mod = identity.mod(of: page) else {
            return CallError("only a mod asks this", kind: "REFUSED", stage: "call")
        }
        guard let permission = channel.permission(for: payload), !mod.granted.contains(permission) else { return nil }

        return CallError("\(mod.id) does not have the \(permission) permission", kind: "NOT_PERMITTED", stage: "call")
    }

    private func settle(_ id: Int, with result: Result<JSONValue, any Error>) {
        guard let question = questions.removeValue(forKey: id) else { return }
        question.timer?.cancel()
        question.answer.resume(with: result)
    }

    private func settleAll(of page: ObjectIdentifier) {
        for (id, question) in questions where question.page == page {
            settle(id, with: .failure(CallError("\(question.channel): the page is gone")))
        }
    }

    private func refusal(_ error: CallError) -> JSONValue {
        .object(["error": error.value])
    }
}
