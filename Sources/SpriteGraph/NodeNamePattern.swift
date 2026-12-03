/// A node-name pattern, matched as SpriteKit matches one.
///
/// SpriteKit compiles a name as an ICU regular expression after replacing each `*` with `.*`
/// and each `?` with `.?`, everywhere in the name, and a node matches when the expression
/// matches its whole name, code point by code point. So `enemy*` and `[a-c]` work as globs,
/// `[^a]` matches any one character but `a`, `a.b` also matches `axb`, and `\*` becomes `\.*`.
/// A lone `*` matches every node, including unnamed ones; other patterns never match a node
/// without a name or with an empty one. A pattern that isn't a valid expression matches nothing.
///
/// Embedded Swift has no `Regex`, so there the expression is a ``NamePatternExpression``, which
/// takes the part of ICU's syntax names use; other patterns match nothing.
nonisolated public struct NodeNamePattern: @unchecked Sendable {
    #if $Embedded
    /// The expression, or nil for a lone `*`.
    private let regex: NamePatternExpression?
    #else
    /// The compiled expression, or nil for a lone `*`. A `Regex` is an immutable value that
    /// isn't marked `Sendable`; the pattern never changes it.
    private let regex: Regex<AnyRegexOutput>?
    #endif

    public init?(_ pattern: String) {
        if pattern == "*" {
            regex = nil
            return
        }
        var expanded = ""
        for scalar in pattern.unicodeScalars {
            switch scalar {
            case "*": expanded += ".*"
            case "?": expanded += ".?"
            default: expanded.unicodeScalars.append(scalar)
            }
        }
        #if $Embedded
        guard let expression = NamePatternExpression(expanded) else { return nil }
        regex = expression
        #else
        guard let expression = Self.swiftExpression(forICU: expanded),
              let regex = try? Regex(expression) else { return nil }
        self.regex = regex.matchingSemantics(.unicodeScalar)
        #endif
    }

    /// Matches the entire name.
    public func matches(_ name: String?) -> Bool {
        guard let regex else { return true }
        guard let name, !name.isEmpty else { return false }
        #if $Embedded
        return regex.matches(name)
        #else
        return (try? regex.wholeMatch(in: name)) != nil
        #endif
    }

    /// Rewrites the places where ICU's syntax differs from Swift's: a `]` first in a set is
    /// a member, an escaped character beyond ASCII is itself, and a `{` outside a set must
    /// start a `{n}`, `{n,}` or `{n,m}` repetition. Returns nil where ICU rejects the pattern.
    #if !$Embedded
    private static func swiftExpression(forICU pattern: String) -> String? {
        let scalars = Array(pattern.unicodeScalars)
        var result = String.UnicodeScalarView()
        var index = 0, setDepth = 0
        func copy(through end: Int) {
            result.append(contentsOf: scalars[index...end])
            index = end + 1
        }
        while index < scalars.count {
            let scalar = scalars[index]
            switch scalar {
            case "\\":
                guard index + 1 < scalars.count else { return nil }
                let escaped = scalars[index + 1]
                if escaped == "Q" {
                    var end = index + 2
                    while end + 1 < scalars.count, !(scalars[end] == "\\" && scalars[end + 1] == "E") { end += 1 }
                    copy(through: min(end + 1, scalars.count - 1))
                } else if !escaped.isASCII {
                    result.append(escaped)
                    index += 2
                } else if "xNpPg".unicodeScalars.contains(escaped), index + 2 < scalars.count, scalars[index + 2] == "{" {
                    guard let close = scalars[(index + 2)...].firstIndex(of: "}") else { return nil }
                    copy(through: close)
                } else {
                    copy(through: index + 1)
                }
            case "[":
                setDepth += 1
                result.append(scalar)
                index += 1
                if index < scalars.count, scalars[index] == "^" { copy(through: index) }
                if index < scalars.count, scalars[index] == "]" {
                    result.append("\\")
                    copy(through: index)
                }
            case "]" where setDepth > 0:
                setDepth -= 1
                copy(through: index)
            case "{" where setDepth == 0:
                var end = index + 1
                let digitsStart = end
                while end < scalars.count, ("0"..."9").contains(scalars[end]) { end += 1 }
                guard end > digitsStart, end < scalars.count else { return nil }
                if scalars[end] == "," {
                    end += 1
                    while end < scalars.count, ("0"..."9").contains(scalars[end]) { end += 1 }
                }
                guard end < scalars.count, scalars[end] == "}" else { return nil }
                copy(through: end)
            default:
                copy(through: index)
            }
        }
        return String(result)
    }
    #endif
}
