//
//  NodeTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

func approx(_ a: Vector2, _ b: Vector2, tolerance: Float = 1e-4) -> Bool {
    abs(a.x - b.x) < tolerance && abs(a.y - b.y) < tolerance
}

func approx(_ a: Float, _ b: Float, tolerance: Float = 1e-4) -> Bool {
    abs(a - b) < tolerance
}

@MainActor @Suite struct NodeTests {
    @Test func lookupSharesActionPathSyntaxAndScope() {
        let root = Node(), left = Node(), right = Node(), target = Node(), local = Node()
        left.name = "left"
        right.name = "right"
        target.name = "enemy2"
        local.name = "enemy3"
        root.addChild(left)
        root.addChild(right)
        right.addChild(target)
        left.addChild(local)
        #expect(left.childNode(withName: "//enemy[1-3]") === local)
        #expect(right.childNode(withName: ".//enemy*") === target)
        #expect(left.childNode(withName: "/right/en*2") === target)
        #expect(left.childNode(withName: "../right/./enemy2") === target)
        #expect(root.childNode(withName: "right//enemy[0-9]") === target)
        #expect(left.childNode(withName: ".") === left)
        #expect(left.childNode(withName: "..") === root)
        #expect(root.childNode(withName: "..") == nil)
    }

    @Test func lookupRejectsMalformedPathsAndTracksTreeChanges() {
        let root = Node(), target = Node()
        target.name = "target"
        root.addChild(target)
        for path in ["", "/", "///target", "target/", "//..", "[z-a]", "[]", "missing"] {
            #expect(root.childNode(withName: path) == nil)
        }
        #expect(root.childNode(withName: "*") === target)
        target.removeFromParent()
        #expect(root.childNode(withName: "//target") == nil)
        #expect(target.childNode(withName: ".") === target)
    }


    @Test func allMatchesPreserveOrderAndRemoveOverlappingResults() {
        let root = Node(), outer = Node(), inner = Node(), first = Node(), second = Node()
        outer.name = "group"
        inner.name = "group"
        first.name = "enemy1"
        second.name = "enemy2"
        root.addChild(outer)
        outer.addChild(first)
        outer.addChild(inner)
        inner.addChild(second)
        let matches = root.nodes(matching: "//group//enemy[1-2]")
        #expect(matches.count == 2)
        #expect(matches[0] === first && matches[1] === second)
        #expect(root.childNode(withName: "//group//enemy[1-2]") === matches.first)
        let parents = root.nodes(matching: "//enemy*/..")
        #expect(parents.count == 2 && parents[0] === outer && parents[1] === inner)
        #expect(root.nodes(matching: "//enemy*/../..").count == 2)
        #expect(root.nodes(matching: ".").first === root)
        #expect(root.nodes(matching: "[z-a]").isEmpty)
        #expect(root.nodes(matching: "//missing").isEmpty)
    }

    @Test func allMatchSnapshotSurvivesTreeMutation() {
        let root = Node()
        for index in 0..<3 { root.addChild(Node(name: "enemy\(index)")) }
        let snapshot = root.nodes(matching: "enemy*")
        for node in snapshot { node.removeFromParent() }
        #expect(snapshot.count == 3 && root.children.isEmpty)
        #expect(snapshot.allSatisfy { $0.parent == nil })
        #expect(root.nodes(matching: "enemy*").isEmpty)
    }

    @Test func matchingEnumerationStopsAndUsesSnapshot() {
        let root = Node()
        let first = Node(name: "enemy1"), second = Node(name: "enemy2")
        root.addChild(first)
        root.addChild(second)
        var visited: [Node] = []
        root.enumerateNodes(matching: "enemy*") { node, stop in
            visited.append(node)
            stop = true
        }
        #expect(visited.count == 1 && visited.first === first)
        visited.removeAll()
        let added = Node(name: "enemy3")
        root.enumerateNodes(matching: "enemy*") { node, _ in
            visited.append(node)
            if node === first {
                second.removeFromParent()
                root.addChild(added)
            }
        }
        #expect(visited.count == 2 && visited[0] === first && visited[1] === second)
        #expect(second.parent == nil)
        #expect(root.nodes(matching: "enemy*").count == 2)
    }

    @Test func matchingEnumerationDeduplicatesAndHandlesEmptyResults() {
        let root = Node(), group = Node(name: "group"), nested = Node(name: "group")
        let target = Node(name: "enemy")
        root.addChild(group)
        group.addChild(nested)
        nested.addChild(target)
        var visited: [Node] = []
        root.enumerateNodes(matching: "//group//enemy") { node, _ in visited.append(node) }
        #expect(visited.count == 1 && visited.first === target)
        for path in ["missing", "[z-a]", "///enemy"] {
            root.enumerateNodes(matching: path) { _, _ in Issue.record("Unexpected callback for \(path)") }
        }
        var innerCount = 0
        root.enumerateNodes(matching: ".") { node, _ in
            node.enumerateNodes(matching: "//enemy") { _, stop in
                innerCount += 1
                stop = true
            }
        }
        #expect(innerCount == 1)
    }

    @Test func hierarchy() {
        let root = Node(name: "root")
        let a = Node(name: "a")
        let b = Node(name: "b")
        root.addChild(a)
        a.addChild(b)
        #expect(b.parent === a)
        #expect(b.isDescendant(of: root))
        #expect(root.childNode(withName: "a") === a)
        #expect(root.childNode(withName: "b") == nil)
        #expect(root.childNode(withName: "//b") === b)

        // Re-parenting removes the node from its old parent.
        root.addChild(b)
        #expect(a.children.isEmpty)
        #expect(root.children.map(\.name) == ["a", "b"])

        b.removeFromParent()
        #expect(b.parent == nil)
        root.removeAllChildren()
        #expect(a.parent == nil && root.children.isEmpty)
    }

    @Test func builderComposesChildren() {
        let includeOptional = false
        let root = Node(name: "root") {
            Node(name: "first")
            if includeOptional {
                Node(name: "optional")
            }
            for i in 0 ..< 3 {
                Node(name: "item\(i)")
            }
        }
        #expect(root.children.map(\.name) == ["first", "item0", "item1", "item2"])
        let sprite = Sprite(color: .red, size: [4, 4]).addChildren {
            Node(name: "child")
        }
        #expect(sprite.children.first?.parent === sprite)
    }

    @Test func worldTransformAndConversion() {
        let root = Node()
        let parent = Node()
        parent.position = [100, 0]
        parent.zRotation = .pi / 2
        parent.scale = [2, 2]
        let child = Node()
        child.position = [10, 0]
        root.addChild(parent)
        parent.addChild(child)

        // (10, 0) scaled ×2 → (20, 0), rotated 90° → (0, 20), translated → (100, 20).
        #expect(approx(child.worldMatrix.translation, [100, 20]))
        #expect(approx(child.convert(.zero, to: root), [100, 20]))
        #expect(approx(root.convert([100, 20], to: child), .zero))
        #expect(approx(child.convert([100, 20], from: root), .zero))
    }

    @Test func framesAndHitTesting() {
        let root = Node()
        let back = Sprite(color: .red, size: [100, 100])
        back.position = [50, 50]
        let front = Sprite(color: .blue, size: [20, 20])
        front.position = [50, 50]
        front.zPosition = 1
        let hidden = Sprite(color: .green, size: [100, 100])
        hidden.isHidden = true
        root.addChildren {
            back
            front
            hidden
        }
        #expect(back.frame == Rect(x: 0, y: 0, width: 100, height: 100))
        let hits = root.nodes(at: [50, 50])
        #expect(hits.count == 2 && hits[0] === front && hits[1] === back)
        #expect(root.nodes(at: [10, 10]).count == 1)
        #expect(root.nodes(at: [200, 200]).isEmpty)

        let child = Sprite(color: .white, size: [10, 10])
        child.position = [100, 0]
        back.addChild(child)
        #expect(back.calculateAccumulatedFrame() == Rect(x: 0, y: 0, width: 155, height: 100))
    }

    @Test func renderAccumulatesAlphaAndZ() {
        let scene = Scene(size: [100, 100])
        let parent = Sprite(color: .red, size: [10, 10])
        parent.alpha = 0.5
        parent.zPosition = 2
        let child = Sprite(color: .blue, size: [10, 10])
        child.alpha = 0.5
        child.zPosition = -1
        parent.addChild(child)
        scene.addChild(parent)

        let frame = scene.makeFrame(viewportSize: [100, 100])
        #expect(frame.vertices.count == 8)
        // Child z (2 - 1 = 1) sorts before parent z (2).
        #expect(frame.vertices[0].color == Color(red: 0, green: 0, blue: 1, alpha: 0.25))
        #expect(frame.vertices[4].color == Color(red: 1, green: 0, blue: 0, alpha: 0.5))
    }

    @Test func hiddenNodesAreSkipped() {
        let scene = Scene(size: [10, 10])
        let parent = Sprite(color: .red, size: [1, 1])
        parent.isHidden = true
        parent.addChild(Sprite(color: .blue, size: [1, 1]))
        scene.addChild(parent)
        #expect(scene.makeFrame(viewportSize: [10, 10]).vertices.isEmpty)
    }

    @Test func resumeUnpausesPausedDescendantsLikeSpriteKit() {
        // Measured with SpriteKit: unpausing a paused scene unpauses each paused child, and
        // stops at children that were running, leaving paused nodes beneath them paused.
        let scene = Node()
        let child = Node(), grandchild = Node(), running = Node(), beneathRunning = Node()
        scene.addChild(child)
        child.addChild(grandchild)
        scene.addChild(running)
        running.addChild(beneathRunning)
        for node in [scene, child, grandchild, beneathRunning] { node.isPaused = true }
        scene.resume()
        #expect(!scene.isPaused && !child.isPaused && !grandchild.isPaused && !running.isPaused)
        #expect(beneathRunning.isPaused)
    }
}

@MainActor @Suite struct RetainedOwnerTests {
    @MainActor final class Wrapper { let node = Node() }

    @Test func parentKeepsChildWrapperAliveWithoutCycle() {
        let root = Node()
        weak var weakWrapper: Wrapper?
        weak var weakNode: Node?
        do {
            let wrapper = Wrapper()
            wrapper.node.retainedOwner = wrapper
            root.addChild(wrapper.node)
            weakWrapper = wrapper
            weakNode = wrapper.node
        }
        #expect(weakWrapper != nil)
        #expect(root.children[0].retainedOwner === weakWrapper)
        root.children[0].removeFromParent()
        #expect(weakWrapper == nil && weakNode == nil)
    }

    @Test func releasingTheTreeReleasesWrappers() {
        weak var weakWrapper: Wrapper?
        do {
            let root = Node()
            let wrapper = Wrapper()
            wrapper.node.retainedOwner = wrapper
            root.addChild(wrapper.node)
            weakWrapper = wrapper
        }
        #expect(weakWrapper == nil)
    }

    @Test func removeAllChildrenAndClearingReleases() {
        let root = Node()
        weak var first: Wrapper?
        weak var second: Wrapper?
        do {
            let a = Wrapper(), b = Wrapper()
            a.node.retainedOwner = a
            b.node.retainedOwner = b
            root.addChild(a.node)
            root.addChild(b.node)
            first = a
            second = b
        }
        root.children[0].retainedOwner = nil
        #expect(first == nil && second != nil)
        root.removeAllChildren()
        #expect(second == nil)
    }
}
