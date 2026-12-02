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
