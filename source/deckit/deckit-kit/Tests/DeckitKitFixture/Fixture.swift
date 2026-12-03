//
//  Fixture.swift
//  DeckitKitFixture
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import DeckitKit

// A module for the tests of both sides of the wire: `answer` echoes its arguments with what it was handed,
// `deep.answer` is a nested method, `emit` emits, `fail` fails with a refusal of `files`, `closed` asks the page,
// `block` holds the main thread past the watchdog's limit, and `dispose` logs that it ran.
final class Fixture: NativeModule {
    // MARK: - Property
    override var methods: [String: Method] {
        [
            "answer": { [context] args in
                .object(["echo": .array(args), "id": .string(context.id), "data": .string(context.data)])
            },
            "deep.answer": { _ in .string("deep") },
            "emit": { [context] _ in
                context.emit("told", .string("a"), .number(1))
                return .null
            },
            "fail": { [context] _ in .string(try context.files.name("a/b")) },
            "closed": { [context] _ in .bool(try await context.page.isClosed()) },
            "block": { _ in
                usleep(1_500_000)
                return .null
            },
        ]
    }

    // MARK: - Initializer
    required init(_ context: ModuleContext) {
        super.init(context)
    }

    // MARK: - Public
    override func dispose() async {
        FileHandle.standardError.write(Data("disposed\n".utf8))
    }

    // MARK: - Private
}

@main
struct Main {
    static func main() {
        NativeEntry.module(Fixture.self)
    }
}
