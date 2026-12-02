//
//  FollowPathTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

/// Expectations measured from SpriteKit's `SKAction.follow` on a node at (200, 200).
@MainActor @Suite struct FollowPathTests {

    let start: Vector2 = [200, 200]

    func path(_ build: (inout Path) -> Void) -> Path {
        var path = Path()
        build(&path)
        return path
    }

    /// Right 100, then up 100.
    var ell: Path {
        path { $0.move(to: .zero); $0.addLine(to: [100, 0]); $0.addLine(to: [100, 100]) }
    }

    /// The node's offset from its start and its rotation at each time, stepping at 120 Hz.
    func run(_ action: Action, rotation: Float = 0, at times: [Double]) -> [(Vector2, Float)] {
        let node = Node()
        node.position = start
        node.zRotation = rotation
        node.run(action)
        var elapsed = 0.0
        return times.map { time in
            while elapsed + 1.0 / 120 < time - 1e-9 {
                node.evaluateActions(seconds: 1.0 / 120)
                elapsed += 1.0 / 120
            }
            node.evaluateActions(seconds: time - elapsed)
            elapsed = time
            return (node.position - start, node.zRotation)
        }
    }

    func near(_ a: Vector2, _ b: Vector2, _ tolerance: Float = 0.01) -> Bool {
        abs(a.x - b.x) <= tolerance && abs(a.y - b.y) <= tolerance
    }

    @Test func followsAtAnEvenPaceAndTurnsAlongThePath() {
        let samples = run(.follow(ell, duration: .seconds(2)), rotation: 0.3, at: [0, 0.25, 1, 1.5, 2, 2.5])
        #expect(samples.map(\.0) == [[0, 0], [25, 0], [100, 0], [100, 50], [100, 100], [100, 100]])
        // The positive y-axis points along the path once the action is under way; at a corner the
        // earlier segment's direction holds.
        let rotations: [Float] = [0.3, -.pi / 2, -.pi / 2, 0, 0, 0]
        #expect(zip(samples.map(\.1), rotations).allSatisfy { abs($0 - $1) < 1e-6 })

        let still = run(.follow(ell, orientToPath: false, duration: .seconds(2)), rotation: 0.3, at: [1.5])
        #expect(still[0].0 == [100, 50] && still[0].1 == 0.3)
    }

    @Test func absolutePathsArePositionsInTheParent() {
        let samples = run(.follow(ell, asOffset: false, orientToPath: false, duration: .seconds(2)), at: [0, 0.5, 2])
        #expect(samples.map(\.0) == [[-200, -200], [-150, -200], [-100, -100]])
    }

    @Test func offsetPathsAddTheirPointsToTheStart() {
        // A path that doesn't start at the origin first moves the node to its start.
        let shifted = path { $0.move(to: [50, 50]); $0.addLine(to: [150, 50]) }
        let samples = run(.follow(shifted, orientToPath: false, duration: .seconds(1)), at: [0, 0.5, 1])
        #expect(samples.map(\.0) == [[50, 50], [100, 50], [150, 50]])
        // Each repetition starts from where the node is, so at once it jumps by the path's start, as
        // SpriteKit's does.
        let repeated = run(.repeat(.follow(shifted, orientToPath: false, duration: .seconds(1)), count: 2), at: [0.9, 1, 2])
        #expect(zip(repeated.map(\.0), [[140, 50], [200, 100], [300, 100]] as [Vector2]).allSatisfy { near($0, $1) })
    }

    @Test func distanceSetsThePaceNotSegmentCount() {
        let unequal = path { $0.move(to: .zero); $0.addLine(to: [10, 0]); $0.addLine(to: [10, 90]) }
        let samples = run(.follow(unequal, orientToPath: false, duration: .seconds(1)), at: [0.05, 0.1, 0.2, 0.5])
        #expect(zip(samples.map(\.0), [[5, 0], [10, 0], [10, 10], [10, 40]] as [Vector2]).allSatisfy { near($0, $1) })
    }

    @Test func curvesAreFollowedByLength() {
        let quad = path { $0.move(to: .zero); $0.addQuadCurve(to: [200, 0], control: [0, 200]) }
        let measured: [Vector2] = [[0.32, 15.40], [7.05, 61.00], [48.79, 99.98], [78.70, 93.52], [131.18, 61.59],
                                   [177.90, 21.46], [200, 0]]
        let samples = run(.follow(quad, duration: .seconds(1)), at: [0.05, 0.2, 0.4, 0.5, 0.7, 0.9, 1])
        #expect(zip(samples.map(\.0), measured).allSatisfy { near($0, $1, 0.05) })
        // SpriteKit's rotations along the curve, to within a degree.
        let turned = run(.follow(quad, duration: .seconds(1)), at: [0.1, 0.25, 0.5, 0.75, 1]).map(\.1)
        let rotations: [Float] = [-0.102, -0.468, -1.954, -2.256, -2.356]
        #expect(zip(turned, rotations).allSatisfy { abs($0 - $1) < 0.005 })

        let cubic = path { $0.move(to: .zero); $0.addCurve(to: [300, 0], control1: [0, 300], control2: [300, 300]) }
        let speed = Action.follow(cubic, speed: 100)
        // SpriteKit: 5.999992847442627 seconds.
        #expect(abs((speed.duration?.seconds ?? 0) - 6) < 0.002)
        let along = run(speed, at: [1, 3, 5]).map(\.0)
        #expect(zip(along, [[13.00, 98.81], [150, 225], [287.00, 98.81]] as [Vector2]).allSatisfy { near($0, $1, 0.2) })
    }

    @Test func closedPathsReturnToTheirStart() {
        var rect = Path()
        rect.addRect(Rect(origin: .zero, size: [100, 50]))
        let samples = run(.follow(rect, orientToPath: false, duration: .seconds(3)), at: [0.5, 1.5, 2.5, 2.9, 3])
        #expect(zip(samples.map(\.0), [[50, 0], [100, 50], [0, 50], [0, 10], [0, 0]] as [Vector2]).allSatisfy { near($0, $1) })
        let line = path { $0.move(to: .zero); $0.addLine(to: [100, 0]); $0.closeSubpath() }
        let back = run(.follow(line, duration: .seconds(2)), at: [1.5, 2])
        let returning: [Float] = [.pi / 2, .pi / 2]
        #expect(zip(back.map(\.0), [[50, 0], [0, 0]] as [Vector2]).allSatisfy { near($0, $1) })
        #expect(zip(back.map(\.1), returning).allSatisfy { abs($0 - $1) < 1e-6 })
    }

    @Test func onlyTheFirstSubpathIsFollowed() {
        let two = path {
            $0.move(to: .zero); $0.addLine(to: [100, 0])
            $0.move(to: [0, 100]); $0.addLine(to: [100, 100])
        }
        #expect(Action.follow(two, speed: 1).duration == .seconds(100))
        let samples = run(.follow(two, orientToPath: false, duration: .seconds(2)), at: [1, 2])
        #expect(samples.map(\.0) == [[50, 0], [100, 0]])
        // A move before the first line starts no subpath of its own.
        let moved = path { $0.move(to: [5, 5]); $0.move(to: .zero); $0.addLine(to: [0, 100]) }
        #expect(Action.follow(moved, speed: 1).duration == .seconds(100))
    }

    @Test func pathsWithoutLength() {
        // A lone point is a position to move to, without turning.
        let point = path { $0.move(to: [30, 40]) }
        let samples = run(.follow(point, asOffset: false, duration: .seconds(1)), at: [0.5, 1])
        #expect(samples.map(\.0) == [[-170, -160], [-170, -160]] && samples.map(\.1) == [0, 0])
        // SpriteKit crashes on an empty path; here it's a wait.
        let empty = run(.follow(Path(), duration: .seconds(1)), at: [0.5])
        #expect(empty[0].0 == .zero)
        // A repeated point turns the node by the segments around it.
        let repeated = path { $0.move(to: .zero); $0.addLine(to: [100, 0]); $0.addLine(to: [100, 0]); $0.addLine(to: [100, 100]) }
        let turns: [Float] = [-.pi / 2, -.pi / 2, 0]
        let turned = run(.follow(repeated, duration: .seconds(2)), at: [0.9, 1, 1.1]).map(\.1)
        #expect(zip(turned, turns).allSatisfy { abs($0 - $1) < 1e-6 })
    }

    @Test func speedSetsTheDuration() {
        #expect(Action.follow(ell, speed: 50).duration == .seconds(4))
        // SpriteKit's duration is the largest float, so the node stays at the path's start.
        #expect(Action.follow(ell, speed: 0).duration == nil && Action.follow(ell, speed: -50).duration == nil)
        #expect(run(.follow(ell, speed: 0), at: [10]).map(\.0) == [.zero])
        let samples = run(.follow(ell, speed: 50), at: [1, 3, 5])
        #expect(samples.map(\.0) == [[50, 0], [100, 50], [100, 100]])
        #expect(Action.follow(ell, duration: .seconds(2)).description == "follow 2.0s")
    }
}
