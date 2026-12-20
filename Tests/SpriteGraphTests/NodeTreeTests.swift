//
//  NodeTreeTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

/// The owner back reference, the tree-change hook and re-adding a child to its own parent.
@MainActor @Suite struct NodeTreeTests {

    final class Wrapper { }

    @Test func ownerIsNotRetained() {
        let node = Node()
        #expect(node.owner == nil)
        var wrapper: Wrapper? = Wrapper()
        node.owner = wrapper
        #expect(node.owner === wrapper)
        wrapper = nil
        #expect(node.owner == nil)
    }

    @Test func hookFollowsAddingAndRemoving() {
        let parent = Node()
        var calls = 0
        parent.onChildrenChange = { changed in
            #expect(changed === parent)
            calls += 1
        }
        let a = Node(), b = Node()
        parent.addChild(a)
        parent.addChild(b)
        #expect(calls == 2)
        a.removeFromParent()
        #expect(calls == 3)
        a.removeFromParent()
        #expect(calls == 3, "a node without a parent changes nothing")
        parent.removeAllChildren()
        #expect(calls == 4)
        parent.removeAllChildren()
        #expect(calls == 4, "no children, no change")
    }

    @Test func movingBetweenParentsCallsBoth() {
        let from = Node(), to = Node(), child = Node()
        from.addChild(child)
        var log = [String]()
        from.onChildrenChange = { _ in log.append("from") }
        to.onChildrenChange = { _ in log.append("to") }
        child.move(toParent: to)
        #expect(log == ["from", "to"])
        #expect(to.children.count == 1 && from.children.isEmpty)
    }

    @Test func actionRemovalCallsTheHook() {
        let scene = Scene(size: [100, 100])
        let node = Node()
        scene.addChild(node)
        var calls = 0
        scene.onChildrenChange = { _ in calls += 1 }
        node.run(.sequence([.wait(for: .seconds(0.1)), .removeFromParent()]))
        scene.advance(by: .seconds(0.2))
        #expect(node.parent == nil)
        #expect(calls == 1)
    }

    @Test func readdingToTheSameParentReorders() {
        let parent = Node()
        let a = Node(), b = Node(), c = Node()
        for node in [a, b, c] { parent.addChild(node) }
        var calls = 0
        parent.onChildrenChange = { _ in calls += 1 }
        parent.insertChild(a, at: 3)
        #expect(parent.children.map { ObjectIdentifier($0) } == [b, c, a].map { ObjectIdentifier($0) })
        #expect(calls == 1, "a reorder is one change")
        parent.addChild(a)
        #expect(parent.children.count == 3)
        parent.insertChild(c, at: 0)
        #expect(parent.children.first === c)
        #expect(parent.children.count == 3)
        #expect(a.parent === parent)
    }

    @Test func insertingPastTheEndAppends() {
        let parent = Node()
        parent.addChild(Node())
        let node = Node()
        parent.insertChild(node, at: 99)
        #expect(parent.children.last === node)
    }
}
