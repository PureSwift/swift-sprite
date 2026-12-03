//
//  NamePatternExpression.swift
//  SpriteGraph
//

/// The regular expressions of node-name patterns, for Embedded Swift, which has no `Regex`.
///
/// It takes the part of ICU's syntax names use, matched code point by code point as ICU does:
/// literal characters and escaped ones, `.` (any character but a line break), sets with ranges and
/// a leading `^`, the `*`, `+`, `?` and `{n}`, `{n,}`, `{n,m}` repetitions with or without a
/// trailing `?`, groups (`(…)` and `(?:…)`), `|`, and `^` and `$`. Anything else, such as `\w`,
/// `[:alpha:]` or a nested set, isn't taken: the pattern matches nothing, as an invalid one does.
nonisolated struct NamePatternExpression: Sendable {

    private indirect enum Atom: Sendable {
        case scalar(Unicode.Scalar)
        case any
        case set(ScalarSet)
        case group([[Piece]])
        case start
        case end
    }

    private struct Piece: Sendable {
        var atom: Atom
        var minimum = 1
        var maximum: Int? = 1
    }

    private struct ScalarSet: Sendable {
        var isNegated = false
        var ranges: [ClosedRange<UInt32>] = []

        func contains(_ scalar: Unicode.Scalar) -> Bool {
            ranges.contains { $0.contains(scalar.value) } != isNegated
        }
    }

    private let alternatives: [[Piece]]

    /// Parses an expression, or returns nil for one this doesn't take or ICU rejects.
    init?(_ pattern: String) {
        var parser = Parser(scalars: Array(pattern.unicodeScalars))
        guard let alternatives = parser.alternatives(), parser.index == parser.scalars.count else { return nil }
        self.alternatives = alternatives
    }

    /// Whether the expression matches all of `name`.
    func matches(_ name: String) -> Bool {
        let scalars = Array(name.unicodeScalars)
        return Self.match(alternatives, in: scalars, at: 0) { $0 == scalars.count }
    }

    // MARK: Matching

    private static func match(
        _ alternatives: [[Piece]], in scalars: [Unicode.Scalar], at index: Int, then rest: (Int) -> Bool
    ) -> Bool {
        alternatives.contains { match($0[...], in: scalars, at: index, then: rest) }
    }

    private static func match(
        _ pieces: ArraySlice<Piece>, in scalars: [Unicode.Scalar], at index: Int, then rest: (Int) -> Bool
    ) -> Bool {
        guard let piece = pieces.first else { return rest(index) }
        return repeatPiece(piece, count: 0, in: scalars, at: index) { end in
            match(pieces.dropFirst(), in: scalars, at: end, then: rest)
        }
    }

    /// Takes as many repeats as it can, then gives them back one at a time.
    private static func repeatPiece(
        _ piece: Piece, count: Int, in scalars: [Unicode.Scalar], at index: Int, then rest: (Int) -> Bool
    ) -> Bool {
        if piece.maximum.map({ count < $0 }) ?? true {
            let more = match(piece.atom, in: scalars, at: index) { end in
                // A repeat that takes nothing can go on forever; once the minimum is met it adds nothing.
                guard end != index || count < piece.minimum else { return false }
                return repeatPiece(piece, count: count + 1, in: scalars, at: end, then: rest)
            }
            if more { return true }
        }
        return count >= piece.minimum && rest(index)
    }

    private static func match(
        _ atom: Atom, in scalars: [Unicode.Scalar], at index: Int, then rest: (Int) -> Bool
    ) -> Bool {
        switch atom {
        case let .scalar(scalar):
            return index < scalars.count && scalars[index] == scalar && rest(index + 1)
        case .any:
            return index < scalars.count && !isLineBreak(scalars[index]) && rest(index + 1)
        case let .set(set):
            return index < scalars.count && set.contains(scalars[index]) && rest(index + 1)
        case let .group(alternatives):
            return match(alternatives, in: scalars, at: index, then: rest)
        case .start:
            return index == 0 && rest(index)
        case .end:
            return index == scalars.count && rest(index)
        }
    }

    /// ICU's line terminators, which `.` doesn't match.
    private static func isLineBreak(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x0A ... 0x0D, 0x85, 0x2028, 0x2029: true
        default: false
        }
    }

    // MARK: Parsing

    private struct Parser {

        let scalars: [Unicode.Scalar]

        var index = 0

        var current: Unicode.Scalar? {
            index < scalars.count ? scalars[index] : nil
        }

        mutating func alternatives() -> [[Piece]]? {
            var alternatives = [[Piece]]()
            while true {
                guard let sequence = sequence() else { return nil }
                alternatives.append(sequence)
                guard current == "|" else { return alternatives }
                index += 1
            }
        }

        mutating func sequence() -> [Piece]? {
            var pieces = [Piece]()
            while let scalar = current, scalar != "|", scalar != ")" {
                guard var atoms = atoms() else { return nil }
                guard var last = atoms.popLast() else { continue }
                pieces += atoms
                guard repetition(of: &last) else { return nil }
                pieces.append(last)
            }
            return pieces
        }

        /// The next atom, or several for a `\Q…\E` run, of which only the last takes a repetition.
        mutating func atoms() -> [Piece]? {
            guard let scalar = current else { return nil }
            index += 1
            switch scalar {
            case "(":
                if current == "?" {
                    guard index + 1 < scalars.count, scalars[index + 1] == ":" else { return nil }
                    index += 2
                }
                guard let alternatives = alternatives(), current == ")" else { return nil }
                index += 1
                return [Piece(atom: .group(alternatives))]
            case ".":
                return [Piece(atom: .any)]
            case "[":
                return set().map { [Piece(atom: .set($0))] }
            case "^":
                return [Piece(atom: .start)]
            case "$":
                return [Piece(atom: .end)]
            case "*", "+", "?", "{":
                // A repetition with nothing to repeat.
                return nil
            case "\\":
                guard let escaped = current else { return nil }
                index += 1
                if escaped == "Q" {
                    var run = [Piece]()
                    while let next = current, !(next == "\\" && index + 1 < scalars.count && scalars[index + 1] == "E") {
                        run.append(Piece(atom: .scalar(next)))
                        index += 1
                    }
                    if current != nil { index += 2 }
                    return run
                }
                return Self.escapedScalar(escaped).map { [Piece(atom: .scalar($0))] }
            default:
                return [Piece(atom: .scalar(scalar))]
            }
        }

        /// The repetition after an atom, if any; false where it's one this doesn't take.
        mutating func repetition(of piece: inout Piece) -> Bool {
            switch current {
            case "*": (piece.minimum, piece.maximum) = (0, nil)
            case "+": (piece.minimum, piece.maximum) = (1, nil)
            case "?": (piece.minimum, piece.maximum) = (0, 1)
            case "{":
                index += 1
                guard let minimum = number() else { return false }
                var maximum: Int? = minimum
                if current == "," {
                    index += 1
                    maximum = number()
                }
                guard current == "}", maximum.map({ minimum <= $0 }) ?? true else { return false }
                (piece.minimum, piece.maximum) = (minimum, maximum)
            default:
                return true
            }
            index += 1
            switch piece.atom {
            case .start, .end: return false
            default: break
            }
            // A lazy repetition matches the same whole names; a possessive one isn't taken.
            if current == "?" { index += 1 }
            return current != "+" && current != "*" && current != "{"
        }

        mutating func number() -> Int? {
            var value: Int?
            while let scalar = current, ("0" ... "9").contains(scalar) {
                value = (value ?? 0) &* 10 &+ Int(scalar.value - 0x30)
                index += 1
            }
            return value
        }

        /// A set after its `[`: a `]` first is a member, and a `-` first or last is itself.
        mutating func set() -> ScalarSet? {
            var set = ScalarSet()
            if current == "^" {
                set.isNegated = true
                index += 1
            }
            var isFirst = true
            while let scalar = current {
                if scalar == "]", !isFirst {
                    index += 1
                    return set
                }
                isFirst = false
                guard let low = setMember() else { return nil }
                if current == "-", index + 1 < scalars.count, scalars[index + 1] != "]" {
                    index += 1
                    guard let high = setMember(), low.value <= high.value else { return nil }
                    set.ranges.append(low.value ... high.value)
                } else {
                    set.ranges.append(low.value ... low.value)
                }
            }
            return nil
        }

        mutating func setMember() -> Unicode.Scalar? {
            guard let scalar = current else { return nil }
            index += 1
            switch scalar {
            case "[":
                // A nested set or a class such as `[:alpha:]`.
                return nil
            case "\\":
                guard let escaped = current else { return nil }
                index += 1
                return Self.escapedScalar(escaped)
            default:
                return scalar
            }
        }

        /// The character an escape stands for. ASCII letters and digits start classes and other
        /// escapes this doesn't take, but for the control characters ICU names with one.
        static func escapedScalar(_ escaped: Unicode.Scalar) -> Unicode.Scalar? {
            switch escaped {
            case "a": "\u{07}"
            case "e": "\u{1B}"
            case "f": "\u{0C}"
            case "n": "\n"
            case "r": "\r"
            case "t": "\t"
            case "0" ... "9", "A" ... "Z", "a" ... "z": nil
            default: escaped
            }
        }
    }
}
