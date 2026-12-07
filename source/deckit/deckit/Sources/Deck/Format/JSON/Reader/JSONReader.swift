//
//  JSONReader.swift
//  Deck
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// JSON text in UTF-8 as RFC 8259 reads it: one value with white space around it. A string is read by its Unicode
// scalars, each member of an object under its own name, the first of one name kept. A value with more than `depth`
// arrays and objects around it is refused, and so is a number a Double holds only as an infinity.
struct JSONReader {
    // An array or an object open, with what it holds so far: an object with the name of the member read next.
    private enum Container {
        case array([JSONValue])
        case object([JSONName: JSONValue], name: JSONName)

        // MARK: - Property
        // MARK: - Initializer
        // MARK: - Public
        // `value` added; an object keeps the first member of one name. What is held is let go of while it changes, so
        // it changes in place.
        mutating func add(_ value: JSONValue) {
            switch self {
            case var .array(items):
                self = .array([])
                items.append(value)
                self = .array(items)

            case .object(var members, let name):
                self = .array([])
                if members[name] == nil {
                    members[name] = value
                }
                self = .object(members, name: name)
            }
        }

        // MARK: - Private
    }

    // MARK: - Property
    private static let depth = 512

    private let scalars: [Unicode.Scalar]
    private var index = 0

    private var next: Unicode.Scalar? {
        index < scalars.count ? scalars[index] : nil
    }

    // MARK: - Initializer
    init(data: Data) throws {
        var scalars: [Unicode.Scalar] = []
        var bytes = data.makeIterator()
        var parser = Unicode.UTF8.ForwardParser()
        while true {
            switch parser.parseScalar(from: &bytes) {
            case let .valid(encoded):
                scalars.append(Unicode.UTF8.decode(encoded))

            case .emptyInput:
                self.scalars = scalars
                return

            case .error:
                throw Self.corrupted("text that is not UTF-8 at scalar \(scalars.count)")
            }
        }
    }

    // MARK: - Public
    mutating func read() throws -> JSONValue {
        // The arrays and objects open around the value read next, the innermost last.
        var containers: [Container] = []
        while true {
            skipSpace()
            guard containers.count <= Self.depth else { throw corrupted("a value nested deeper than \(Self.depth)") }
            guard let scalar = next else { throw corrupted("no value") }

            var value: JSONValue
            switch scalar {
            case "{":
                index += 1
                skipSpace()
                guard take("}") else {
                    containers.append(.object([:], name: try name()))
                    continue
                }
                value = .object([:])

            case "[":
                index += 1
                skipSpace()
                guard take("]") else {
                    containers.append(.array([]))
                    continue
                }
                value = .array([])

            case "\"":
                value = .string(try string())

            case "t":
                try literal("true")
                value = .bool(true)

            case "f":
                try literal("false")
                value = .bool(false)

            case "n":
                try literal("null")
                value = .null

            case "-", "0"..."9":
                value = .number(try number())

            default:
                throw corrupted("no value")
            }

            // The value is put in the container around it, and each container it closes in the one around that.
            while true {
                skipSpace()
                guard var container = containers.popLast() else {
                    guard next == nil else { throw corrupted("more text after the value") }
                    return value
                }

                container.add(value)
                if take(",") {
                    if case let .object(members, _) = container {
                        skipSpace()
                        container = .object(members, name: try name())
                    }
                    containers.append(container)
                    break
                }

                switch container {
                case let .array(items):
                    guard take("]") else { throw corrupted("an array not closed") }
                    value = .array(items)

                case let .object(members, _):
                    guard take("}") else { throw corrupted("an object not closed") }
                    value = .object(members)
                }
            }
        }
    }

    // MARK: - Private
    // A name and the colon after it, with white space between.
    private mutating func name() throws -> JSONName {
        guard next == "\"" else { throw corrupted("no name") }
        let name = JSONName(try string())
        skipSpace()
        guard take(":") else { throw corrupted("no colon after a name") }
        return name
    }

    private mutating func string() throws -> String {
        index += 1
        var text = String.UnicodeScalarView()
        while true {
            guard let scalar = next else { throw corrupted("a string not closed") }
            index += 1

            switch scalar {
            case "\"":
                return String(text)

            case "\\":
                text.append(try escaped())

            case "\u{0}"..."\u{1F}":
                throw corrupted("a control character in a string")

            default:
                text.append(scalar)
            }
        }
    }

    // The scalar an escape after a backslash stands for; a surrogate pair is one scalar.
    private mutating func escaped() throws -> Unicode.Scalar {
        guard let scalar = next else { throw corrupted("an escape not finished") }
        index += 1

        switch scalar {
        case "\"", "\\", "/":
            return scalar

        case "b":
            return "\u{8}"

        case "f":
            return "\u{C}"

        case "n":
            return "\n"

        case "r":
            return "\r"

        case "t":
            return "\t"

        case "u":
            let unit = try codeUnit()
            if let scalar = Unicode.Scalar(unit) { return scalar }
            guard unit < 0xDC00, take("\\"), take("u") else { throw corrupted("a lone surrogate") }
            let low = try codeUnit()
            guard (0xDC00...0xDFFF).contains(low) else { throw corrupted("a lone surrogate") }
            return Unicode.Scalar(0x10000 + (unit - 0xD800) << 10 + (low - 0xDC00))!

        default:
            throw corrupted("an unknown escape")
        }
    }

    // The four hexadecimal digits after "\u".
    private mutating func codeUnit() throws -> UInt32 {
        var unit: UInt32 = 0
        for _ in 0..<4 {
            guard let digit = next, digit.isASCII, let value = UInt32(String(digit), radix: 16) else {
                throw corrupted("an escape without four hexadecimal digits")
            }
            unit = unit << 4 + value
            index += 1
        }
        return unit
    }

    private mutating func number() throws -> Double {
        let start = index
        _ = take("-")
        if !take("0") {
            guard digits() else { throw corrupted("a number without digits") }
        }
        if take(".") {
            guard digits() else { throw corrupted("a fraction without digits") }
        }
        if take("e") || take("E") {
            _ = take("+") || take("-")
            guard digits() else { throw corrupted("an exponent without digits") }
        }

        let text = String(String.UnicodeScalarView(scalars[start..<index]))
        guard let number = Double(text), number.isFinite else { throw corrupted("\(text) is not a finite number") }
        return number
    }

    // Whether one digit or more were taken.
    private mutating func digits() -> Bool {
        let start = index
        while let scalar = next, ("0"..."9").contains(scalar) {
            index += 1
        }
        return index > start
    }

    private mutating func literal(_ word: String) throws {
        for scalar in word.unicodeScalars {
            guard take(scalar) else { throw corrupted("no value") }
        }
    }

    private mutating func take(_ scalar: Unicode.Scalar) -> Bool {
        guard next == scalar else { return false }
        index += 1
        return true
    }

    private mutating func skipSpace() {
        while let scalar = next, [" ", "\t", "\n", "\r"].contains(scalar) {
            index += 1
        }
    }

    private func corrupted(_ description: String) -> DecodingError {
        Self.corrupted("\(description) at scalar \(index)")
    }

    private static func corrupted(_ description: String) -> DecodingError {
        .dataCorrupted(DecodingError.Context(codingPath: [], debugDescription: description))
    }
}
