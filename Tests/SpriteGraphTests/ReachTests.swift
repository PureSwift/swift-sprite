//
//  ReachTests.swift
//  SpriteGraphTests
//

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif
import Testing
import SpriteCore
@testable import SpriteGraph

/// Expectations measured from SpriteKit's reach actions on chains rooted at (400, 400).
@MainActor @Suite struct ReachTests {

    /// A scene holding a chain of joints with the given lengths and rotations; the last node is
    /// the end that reaches.
    func chain(_ lengths: [Float], rotations: [Float]? = nil) -> (Scene, [Node]) {
        let scene = Scene(size: [800, 800])
        let root = Node()
        root.position = [400, 400]
        scene.addChild(root)
        var nodes = [root]
        for length in lengths {
            let node = Node()
            node.position = [length, 0]
            nodes.last!.addChild(node)
            nodes.append(node)
        }
        for (node, rotation) in zip(nodes, rotations ?? []) { node.zRotation = rotation }
        return (scene, nodes)
    }

    func advance(_ scene: Scene, seconds: Double) {
        for _ in 0 ..< Int((seconds * 120).rounded()) { scene.advance(by: .seconds(1.0 / 120)) }
    }

    /// The joints' rotations once a reach for `target` is done.
    func reached(_ lengths: [Float], rotations: [Float]? = nil, target: Vector2,
                 configure: ([Node]) -> Void = { _ in }) -> [Float] {
        let (scene, nodes) = chain(lengths, rotations: rotations)
        configure(nodes)
        nodes.last!.run(.reach(to: target, rootNode: nodes[0], duration: .zero))
        scene.advance(by: .seconds(1.0 / 120))
        return nodes.dropLast().map(\.zRotation)
    }

    func near(_ a: [Float], _ b: [Float], _ tolerance: Float = 0.001) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy { abs($0 - $1) <= tolerance }
    }

    @Test func solvesAsSpriteKitDoes() {
        // SpriteKit's turns stop short of the target, where its solver gives up.
        #expect(near(reached([100, 100], target: [500, 550]), [0.51224, 0.93213]))
        #expect(near(reached([100, 100], target: [400, 600]), [1.35942, 0.41380]))
        #expect(near(reached([100, 100], target: [450, 500]), [0.125719, 1.962862]))
        #expect(near(reached([100, 100], target: [350, 550]), [1.222133, 1.332219]))
        #expect(near(reached([100, 100], target: [550, 300]), [-0.120165, -0.927818]))
        #expect(near(reached([100, 100], rotations: [1, 0], target: [600, 400]), [0.211146, -0.413368]))
        #expect(near(reached([100, 100], rotations: [0.5, -0.5], target: [500, 550]), [0.51263, 0.93152]))
        #expect(near(reached([80, 60, 40], target: [450, 520]), [0.464592, 0.950441, 1.047502]))
        #expect(near(reached([80, 60, 40], rotations: [0.3, 0.4, -0.2], target: [480, 480]), [0.309661, 0.501380, 2.018078]))
        #expect(near(reached([80, 60, 40], target: [600, 300]), [-0.431166, -0.062603, 0.020667]))
        #expect(near(reached([50, 50, 50, 50], target: [450, 550]), [0.334724, 0.569289, 0.823320, 0.256106]))
    }

    @Test func outOfReachStretchesTowardTheTarget() {
        #expect(near(reached([100, 100], target: [800, 800]), [0.77694, 0.01025]))
        // Pointing straight away or straight at it, nothing turns.
        #expect(reached([100, 100], target: [300, 400]) == [0, 0])
        #expect(reached([80, 60, 40], target: [700, 400]) == [0, 0, 0])
        // Within a point of the target, nothing turns either.
        #expect(reached([100, 100], target: [600, 400]) == [0, 0])
        #expect(reached([100, 100], rotations: [0, 0.2], target: [600, 420]) == [0, 0.2])
        // One turn brings it within a point.
        #expect(near(reached([100, 100], target: [600, 420]), [0, 0.197396]))
    }

    @Test func jointsTurnTheShorterWay() {
        // The end node's parent turns through three-quarters of a turn, so it goes the other way.
        #expect(near(reached([80, 60, 40], target: [300, 450]), [2.592604, 0.956797, -2.630053]))
        // Rotations past a half turn are kept, and added to.
        for (start, aim) in [(Float(7), Float(7.5)), (3, 3.5), (-3, -3.5)] {
            let (scene, nodes) = chain([100, 100], rotations: [0, start])
            nodes[2].run(.reach(to: [500 + 300 * cosf(aim), 400 + 300 * sinf(aim)], rootNode: nodes[1], duration: .zero))
            scene.advance(by: .seconds(1.0 / 120))
            #expect(abs(nodes[1].zRotation - aim) < 0.001)
        }
        // A joint starting outside its limits is brought within them.
        #expect(near(reached([100, 100], rotations: [3, 0], target: [550, 300]) {
            $0[0].reachConstraints = ReachConstraints(lowerAngleLimit: -1, upperAngleLimit: 1)
        }, [-0.121082, -0.926370]))
    }

    @Test func constraintsLimitEachTurn() {
        #expect(near(reached([100, 100], target: [400, 600]) { $0[1].reachConstraints = ReachConstraints(lowerAngleLimit: 0, upperAngleLimit: 0.5) },
                     [1.36148, 0.40993]))
        #expect(near(reached([100, 100], target: [400, 600]) { $0[0].reachConstraints = ReachConstraints(lowerAngleLimit: -0.2, upperAngleLimit: 0.2) },
                     [0.2, 1.86908]))
        // SpriteKit's default limits leave a joint free.
        #expect(near(reached([100, 100], target: [550, 300]) { nodes in
            for node in nodes { node.reachConstraints = ReachConstraints() }
        }, [-0.120165, -0.927818]))
        #expect(ReachConstraints() == ReachConstraints(lowerAngleLimit: 0, upperAngleLimit: 2 * .pi))
    }

    @Test func jointsTurnEvenlyToTheirEnds() {
        let (scene, nodes) = chain([100, 100])
        nodes[2].run(.reach(to: [500, 550], rootNode: nodes[0], duration: .seconds(1)))
        advance(scene, seconds: 0.25)
        #expect(near(nodes.map(\.zRotation), [0.51224 / 4, 0.93213 / 4, 0]))
        advance(scene, seconds: 0.75)
        #expect(near(nodes.map(\.zRotation), [0.51224, 0.93213, 0]) && !nodes[2].hasActions)

        // The target is taken when the action starts.
        let (scene2, nodes2) = chain([100, 100])
        let target = Node()
        target.position = [500, 550]
        scene2.addChild(target)
        target.run(.move(by: [-200, 0], duration: .seconds(1)))
        nodes2[2].run(.reach(to: target, rootNode: nodes2[0], duration: .seconds(1)))
        advance(scene2, seconds: 1.5)
        #expect(near(nodes2.map(\.zRotation), [0.51224, 0.93213, 0]))

        let (scene3, nodes3) = chain([100, 100])
        nodes3[2].run(.reach(to: [500, 550], rootNode: nodes3[0], duration: .seconds(1)).timingMode(.easeIn))
        advance(scene3, seconds: 0.5)
        #expect(near(nodes3.map(\.zRotation), [0.51224 * 0.375, 0.93213 * 0.375, 0]))
        #expect(Action.reach(to: [1, 2], rootNode: nil, duration: .seconds(1)).description == "reach 1.0s")
    }

    @Test func speedSetsTheDurationWhenMade() {
        // SpriteKit's durations at 100 points a second.
        let (scene, nodes) = chain([100, 100])
        #expect(abs(Action.reach(to: [500, 550], rootNode: nodes[0], velocity: 100).duration!.seconds - 1.674275) < 1e-4)
        #expect(abs(Action.reach(to: [400, 600], rootNode: nodes[0], velocity: 100).duration!.seconds - 2.721873) < 1e-4)
        #expect(abs(Action.reach(to: [800, 800], rootNode: nodes[0], velocity: 50).duration!.seconds - 2.736152) < 1e-4)
        #expect(abs(Action.reach(to: [600, 420], rootNode: nodes[0], velocity: 10).duration!.seconds - 1.727165) < 1e-4)
        // One joint turning a radian with a 100-point arm.
        let (singleScene, single) = chain([100])
        #expect(abs(Action.reach(to: [400 + 150 * cosf(1), 400 + 150 * sinf(1)], rootNode: single[0], velocity: 100)
            .duration!.seconds - 0.874430) < 1e-4)
        // The chain is the root's first children, as it is now; a node can be a target too.
        let target = Node()
        target.position = [500, 550]
        scene.addChild(target)
        let fixed = Action.reach(to: target, rootNode: nodes[0], velocity: 100)
        #expect(abs(fixed.duration!.seconds - 1.674275) < 1e-4)
        let grandchild = Node()
        grandchild.position = [0, 30]
        nodes[2].addChild(grandchild)
        #expect(Action.reach(to: [500, 550], rootNode: nodes[0], velocity: 100).duration != fixed.duration)
        // Too slow to get under way.
        #expect(Action.reach(to: [500, 550], rootNode: nodes[0], velocity: 0).duration == nil)
        #expect(Action.reach(to: [400, 500], rootNode: Node(), velocity: 100).duration == .zero)
        withExtendedLifetime(singleScene) { }
    }

    @Test func onlyAncestorsTurn() {
        let (scene, nodes) = chain([100, 100])
        // The root alone: SpriteKit warns and nothing turns.
        nodes[0].run(.reach(to: [500, 550], rootNode: nodes[0], duration: .seconds(0.5)))
        // A node outside the root's subtree.
        let stray = Node()
        stray.position = [100, 100]
        scene.addChild(stray)
        stray.run(.reach(to: [500, 550], rootNode: nodes[1], duration: .seconds(0.5)))
        advance(scene, seconds: 1)
        #expect(nodes.map(\.zRotation) == [0, 0, 0] && stray.zRotation == 0)

        // A root of the end's parent turns only it.
        let (scene1, nodes1) = chain([100, 100])
        nodes1[2].run(.reach(to: [500, 500], rootNode: nodes1[1], duration: .zero))
        scene1.advance(by: .seconds(1.0 / 120))
        #expect(near(nodes1.map(\.zRotation), [0, .pi / 2, 0]))

        // Without a root, every ancestor turns but the scene.
        let (scene2, nodes2) = chain([100])
        nodes2[1].run(.reach(to: .zero, rootNode: nil, duration: .zero))
        scene2.advance(by: .seconds(1.0 / 120))
        #expect(abs(nodes2[0].zRotation + 3 * .pi / 4) < 1e-4 && scene2.zRotation == 0)
    }
}
