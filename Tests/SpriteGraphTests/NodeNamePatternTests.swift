//
//  NodeNamePatternTests.swift
//  SpriteGraphTests
//

import Testing
@testable import SpriteGraph

/// Name patterns, against the nodes SpriteKit's `enumerateChildNodes(withName:)` visited.
@MainActor @Suite struct NodeNamePatternTests {

    private static let names: [String?] = [
        "a", "b", "1", "*", "?", ".", "[", "]", "\\", "-", "^", "!", ",", "ab", "aa", "axb", "a.b",
        "(a)", "a|b", "xy", "x.y", "x*y", "xzzy", "A", "a b", "a\nb", "é", "e\u{301}", "日", "🙂", "", nil,
    ]

    private func matches(_ pattern: String) -> [String?] {
        guard let compiled = NodeNamePattern(pattern) else { return [] }
        return Self.names.filter { compiled.matches($0) }
    }

    @Test func starsAndQuestionMarksAreWildcards() {
        #expect(matches("*") == Self.names)
        #expect(matches("**") == Self.names.filter { $0 != nil && $0 != "" && $0 != "a\nb" })
        #expect(matches("a*") == ["a", "ab", "aa", "axb", "a.b", "a|b", "a b"])
        #expect(matches("?") == ["a", "b", "1", "*", "?", ".", "[", "]", "\\", "-", "^", "!", ",", "A", "é", "日", "🙂"])
        #expect(matches("x?y") == ["xy", "x.y", "x*y"])
        #expect(Set(matches("??")) == Set(matches("?") + ["ab", "aa", "xy"]))
        // Characters are matched by code point, so a decomposed é is two.
        #expect(NodeNamePattern("?")?.matches("e\u{301}") == false && NodeNamePattern("??")?.matches("e\u{301}") == true)
    }

    @Test func setsNegateWithACaret() {
        #expect(matches("[^a]") == ["b", "1", "*", "?", ".", "[", "]", "\\", "-", "^", "!", ",", "A", "é", "日", "🙂"])
        #expect(matches("[!a]") == ["a", "!"])
        #expect(matches("[^a,b]") == matches("[^a]").filter { $0 != "b" && $0 != "," })
        #expect(matches("[a,]") == ["a", ","])
        #expect(matches("[a-]") == ["a", "-"] && matches("[-a]") == ["a", "-"])
        #expect(matches("[]a]") == ["a", "]"] && matches("[^]a]") == matches("[^a]").filter { $0 != "]" })
        #expect(matches("[*]") == ["*", "."] && matches("[?]") == ["?", "."])
        #expect(matches("[[:alpha:]]") == ["a", "b", "A", "é", "日"])
    }

    @Test func backslashesEscapeTheExpression() {
        #expect(matches("\\[") == ["["] && matches("\\]") == ["]"] && matches("\\\\") == ["\\"])
        #expect(matches("[\\]]") == ["]"] && matches("[\\^]") == ["^"])
        #expect(matches("\\*") == ["."])
        #expect(matches("x\\*y") == ["xy", "x.y"])
        #expect(matches("\\é") == ["é"])
        #expect(matches("\\Qa\\E") == ["a"])
        #expect(matches("\\a").isEmpty)
    }

    @Test func otherCharactersAreRegularExpressions() {
        #expect(matches("a.b") == ["axb", "a.b", "a|b", "a b"])
        #expect(matches("a|b") == ["a", "b"])
        #expect(matches("(a)") == ["a"])
        #expect(matches("a{2}") == ["aa"])
        #expect(matches("a\\sb") == ["a b", "a\nb"])
        #expect(matches("\\w") == ["a", "b", "1", "A", "é", "日"])
    }

    @Test func invalidExpressionsMatchNothing() {
        for pattern in ["[]", "[", "[a", "[^]", "[[]", "[9-0]", "a(", "(", "+", "{", "a{", "{2}", "a{,2}", "\\", "a\\", "[a\\]"] {
            #expect(NodeNamePattern(pattern) == nil, "\(pattern)")
        }
        #expect(NodeNamePattern("]")?.matches("]") == true)
    }

    /// Embedded Swift's expressions, against the `Regex` other builds use, for every pattern
    /// above and more.
    @Test func embeddedExpressionsMatchAsRegexDoes() {
        func expanded(_ pattern: String) -> String {
            pattern.unicodeScalars.map { $0 == "*" ? ".*" : $0 == "?" ? ".?" : String($0) }.joined()
        }
        let taken = [
            "a", "**", "a*", "?", "x?y", "??", "[^a]", "[!a]", "[^a,b]", "[a,]", "[a-]", "[-a]", "[]a]",
            "[^]a]", "[*]", "[?]", "\\[", "\\]", "\\\\", "[\\]]", "[\\^]", "\\*", "x\\*y", "\\é", "\\Qa\\E",
            "\\Qa*\\E", "\\a", "a.b", "a|b", "(a)", "(?:a|x)y", "a{2}", "a{1,}", "a{0,1}b", "a+", "a+?", "(a|b)+",
            "]", "}", "x.y", "enemy[1-3]", "[a-c,x-z]", "[🐱,🐶]", "*[0-9]*end", "^a$", "a\\.b", "[\\.]", "日*",
            // A `?` stands for `.?`, so this is a group, not a lookahead.
            "(?=a)",
        ]
        let rejected = [
            "[]", "[", "[a", "[^]", "[[]", "[9-0]", "a(", "(", "+", "{", "a{", "{2}", "a{,2}", "\\", "a\\", "[a\\]",
            "\\w", "\\sb", "[[:alpha:]]", "a++", "a{2}{3}",
        ]
        let names = Self.names.compactMap { $0 }.filter { !$0.isEmpty }
            + ["aaa", "aab", "xay", "ay", "enemy2", "enemy4", "item42end", "itemend", "y", "🐱", "a.b", "日本"]
        for pattern in taken {
            guard let expression = NamePatternExpression(expanded(pattern)) else {
                Issue.record("\(pattern) isn't taken")
                continue
            }
            let regex = NodeNamePattern(pattern)
            #expect(regex != nil, "\(pattern)")
            for name in names {
                #expect(expression.matches(name) == regex?.matches(name), "\(pattern) on \(name)")
            }
        }
        for pattern in rejected {
            #expect(NamePatternExpression(expanded(pattern)) == nil, "\(pattern)")
        }
    }

    @Test func pathsSplitBeforeMatching() {
        let root = Node()
        for name in ["ab", ".", "a.b"] {
            let node = Node()
            node.name = name
            let child = Node()
            child.name = "c"
            node.addChild(child)
            root.addChild(node)
        }
        #expect(root.nodes(matching: "a.b/c").map { $0.parent?.name } == ["a.b"])
        #expect(root.nodes(matching: "?/c").map { $0.parent?.name } == ["."])
        #expect(root.nodes(matching: "(ab|x)/c").map { $0.parent?.name } == ["ab"])
        #expect(root.nodes(matching: "./c").isEmpty)
        #expect(root.nodes(matching: "[/]").isEmpty)
    }
}
