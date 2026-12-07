//
//  PackageModule.swift
//  Package
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import Deckit
import DeckitKit

// The package file of a mod's folder, package.toml beside its manifest, read with the TOML a manifest is read with:
// `read(folder)` answers `{ file, dependencies }`, `file` what its text holds, an empty table where there is none or
// `folder` names no folder, and `dependencies`, where `file.dependencies` is a table, its pairs `[id, value]` in the
// order written. Refused of kind NOT_LOADABLE for a file that does not read and, with the line, for text that is no
// TOML.
final class PackageModule: NativeModule {
    // MARK: - Property
    private static let file = "package.toml"

    override var methods: [String: Method] {
        [
            "read": { [context] args in
                guard case let .string(folder) = args.first else {
                    throw context.files.refuse("INVALID_ARGUMENT", "read takes the path of a folder")
                }
                // No file holds what an empty text holds.
                let text = try Self.text(of: (folder as NSString).appendingPathComponent(Self.file), context) ?? ""
                let table: TOMLTable
                do throws(TOMLError) {
                    table = try TOMLParser().parse(text)
                } catch {
                    throw context.files.refuse("NOT_LOADABLE", "\(Self.file): \(error.message)")
                }
                var answer: [JSONName: JSONValue] = ["file": JSONValue(.table(table))]
                if case let .table(dependencies)? = table["dependencies"] {
                    answer["dependencies"] = .array(dependencies.map { id, value in
                        .array([.string(id.text), JSONValue(value)])
                    })
                }
                return Value(.object(answer))
            },
        ]
    }

    // MARK: - Initializer
    required init(_ context: ModuleContext) {
        super.init(context)
    }

    // MARK: - Public
    // MARK: - Private
    // The text of `path`, none where nothing is there or a file stands for a folder on the way.
    private static func text(of path: String, _ context: ModuleContext) throws -> String? {
        let refused = { context.files.refuse("NOT_LOADABLE", "\(file): \(String(cString: strerror(errno)))") }
        let descriptor = open(path, O_RDONLY | O_CLOEXEC)
        guard descriptor >= 0 else {
            if errno == ENOENT || errno == ENOTDIR { return nil }
            throw refused()
        }
        defer { close(descriptor) }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 1 << 16)
        while true {
            let count = read(descriptor, &buffer, buffer.count)
            if count < 0, errno == EINTR { continue }
            guard count >= 0 else { throw refused() }
            if count == 0 { return String(decoding: data, as: UTF8.self) }
            data.append(contentsOf: buffer[..<count])
        }
    }
}

@main
struct Main {
    static func main() {
        NativeEntry.module(PackageModule.self)
    }
}
