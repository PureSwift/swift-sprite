//
//  ReversedActionTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

/// Reversed actions, against values measured from SpriteKit's `reversed()`.
@MainActor @Suite struct ReversedActionTests {

    /// A sprite as the SpriteKit probe set one up, in a scene.
    private func sprite() -> (Scene, Sprite) {
        let scene = Scene(size: [10, 10])
        let sprite = Sprite(color: Color(red: 0.1, green: 0.2, blue: 0.3, alpha: 0.5), size: [10, 20])
        sprite.position = [5, 7]
        sprite.zRotation = 0.3
        sprite.scale = [1.5, 1]
        sprite.alpha = 0.6
        sprite.colorBlendFactor = 0.4
        scene.addChild(sprite)
        return (scene, sprite)
    }

    private func close(_ a: Float, _ b: Float, within tolerance: Float = 1e-3) -> Bool { abs(a - b) <= tolerance }

    private func close(_ a: Vector2, _ b: Vector2, within tolerance: Float = 1e-3) -> Bool {
        close(a.x, b.x, within: tolerance) && close(a.y, b.y, within: tolerance)
    }

    @Test func actionsByAnAmountGoBackByIt() {
        let (scene, sprite) = sprite()
        sprite.run(Action.group([
            .move(by: [100, 50], duration: .seconds(1)),
            .rotate(by: 1, duration: .seconds(1)),
            .scale(by: [2, 4], duration: .seconds(1)),
            .resize(by: [10, 20], duration: .seconds(1)),
        ]).reversed())
        scene.advance(by: .milliseconds(250))
        #expect(close(sprite.position, [-20, -5.5]))
        #expect(close(sprite.zRotation, 0.05))
        #expect(close(sprite.scale, [1.3125, 0.8125]))
        #expect(close(sprite.size, [7.5, 15]))
        scene.advance(by: .milliseconds(750))
        #expect(close(sprite.position, [-95, -43]))
        #expect(close(sprite.zRotation, -0.7))
        #expect(close(sprite.scale, [0.75, 0.25]))
        #expect(close(sprite.size, [0, 0]))
    }

    @Test func actionsToAValueDoNothingForTheirDuration() {
        let (scene, sprite) = sprite()
        let actions: [Action] = [
            .move(to: [100, 50], duration: .seconds(1)), .moveTo(x: 100, duration: .seconds(1)),
            .rotate(to: 1, duration: .seconds(1)), .rotate(to: 1, duration: .seconds(1), shortestUnitArc: true),
            .scale(to: 2, duration: .seconds(1)), .scaleTo(x: 3, duration: .seconds(1)),
            .scale(toSize: [30, 40], duration: .seconds(1)), .resize(to: [40, 50], duration: .seconds(1)),
        ]
        for action in actions {
            #expect(action.reversed().duration == .seconds(1))
        }
        sprite.run(.group(actions.map { $0.reversed() }))
        scene.advance(by: .milliseconds(500))
        #expect(sprite.hasActions)
        scene.advance(by: .milliseconds(600))
        #expect(!sprite.hasActions)
        #expect(sprite.position == [5, 7] && sprite.zRotation == 0.3 && sprite.scale == [1.5, 1] && sprite.size == [10, 20])
    }

    @Test func fadesReverseAtOnce() {
        let cases: [(Action, Float)] = [
            (.fadeIn(duration: .seconds(1)), 0), (.fadeOut(duration: .seconds(1)), 1),
            (.fadeAlpha(to: 1, duration: .seconds(1)), 1), (.fadeAlpha(to: 0, duration: .seconds(1)), 0),
            (.fadeAlpha(to: 0.1, duration: .seconds(1)), 0.1), (.fadeAlpha(by: -0.2, duration: .seconds(1)), 0.8),
            (.fadeAlpha(by: 0.3, duration: .seconds(1)), 0.3),
        ]
        for (action, alpha) in cases {
            let (scene, sprite) = sprite()
            #expect(action.reversed().duration == .zero)
            sprite.run(action.reversed())
            scene.advance(by: .milliseconds(1))
            #expect(close(sprite.alpha, alpha), "\(action)")
        }
    }

    @Test func speedsAndStrengthsChangeByTheReciprocalAtOnce() {
        let cases: [(Action, Float)] = [
            (.changeSpeed(by: 2, duration: .seconds(1)), 1), (.changeSpeed(by: 0, duration: .seconds(1)), 0),
            (.changeSpeed(to: 3, duration: .seconds(1)), 2), (.changeSpeed(to: 0.5, duration: .seconds(1)), 2),
        ]
        for (action, speed) in cases {
            let scene = Scene(size: [10, 10])
            let node = Node()
            node.speed = 2
            scene.addChild(node)
            node.run(action.reversed())
            scene.advance(by: .milliseconds(1))
            #expect(close(node.speed, speed) && !node.hasActions, "\(action)")
        }
        let scene = Scene(size: [10, 10])
        let scaled = FieldNode.radialGravity(), set = FieldNode.radialGravity()
        scaled.strength = 2
        set.strength = 2
        scene.addChild(scaled)
        scene.addChild(set)
        scaled.run(Action.strength(by: 3, duration: .seconds(1)).reversed())
        set.run(Action.strength(to: 5, duration: .seconds(1)).reversed())
        scene.advance(by: .milliseconds(1))
        #expect(close(scaled.strength, 2.0 / 3) && set.strength == 2)
    }

    @Test func colorizingHeadsForTheOppositeColor() {
        let (scene, sprite) = sprite()
        sprite.run(Action.colorize(with: Color(red: 0.2, green: 0.5, blue: 0.7, alpha: 0.6), blendFactor: 0.3,
            duration: .seconds(1)).reversed())
        scene.advance(by: .milliseconds(500))
        let half = sprite.color
        #expect(close(half.red, 0.45) && close(half.green, 0.35) && close(half.blue, 0.3) && close(half.alpha, 0.45))
        #expect(close(sprite.colorBlendFactor, 0.55))
        scene.advance(by: .milliseconds(500))
        let end = sprite.color
        #expect(close(end.red, 0.8) && close(end.green, 0.5) && close(end.blue, 0.3) && close(end.alpha, 0.4))
        #expect(close(sprite.colorBlendFactor, 0.7))
    }

    @Test func blendFactorsAloneReverseTheirFactor() {
        let (scene, sprite) = sprite()
        sprite.run(Action.colorize(withBlendFactor: 0.9, duration: .seconds(1)).reversed())
        scene.advance(by: .seconds(1))
        #expect(close(sprite.colorBlendFactor, 0.1) && sprite.color == Color(red: 0.1, green: 0.2, blue: 0.3, alpha: 0.5))
    }

    @Test func textureAnimationsPlayBackwards() {
        let a = Texture(id: TextureID(rawValue: 201), textureSize: [1, 1])
        let b = Texture(id: TextureID(rawValue: 202), textureSize: [1, 1])
        let c = Texture(id: TextureID(rawValue: 203), textureSize: [1, 1])
        let scene = Scene(size: [10, 10])
        let sprite = Sprite(texture: a)
        scene.addChild(sprite)
        sprite.run(Action.animate(with: [a, b, c], timePerFrame: .milliseconds(300)).reversed())
        var shown: [TextureID?] = []
        for step in [100, 250, 300, 300] {
            scene.advance(by: .milliseconds(step))
            shown.append(sprite.texture?.id)
        }
        #expect(shown == [c.id, b.id, a.id, a.id])
    }

    @Test func timingModesAndSpeedsAreKept() {
        let (scene, sprite) = sprite()
        sprite.run(Action.move(by: [100, 0], duration: .seconds(1)).timingMode(.easeIn).speed(2).reversed())
        scene.advance(by: .milliseconds(250))
        #expect(close(sprite.position.x, -32.5))
    }

    @Test func sequencesRunBackwardsWithoutTheirTiming() {
        let (scene, sprite) = sprite()
        let sequence = Action.sequence([.move(by: [100, 0], duration: .milliseconds(500)),
                                        .rotate(by: 1, duration: .milliseconds(250))])
        sprite.run(sequence.timingMode(.easeIn).speed(2).reversed())
        scene.advance(by: .milliseconds(100))
        #expect(close(sprite.zRotation, -0.1) && sprite.position.x == 5)
        scene.advance(by: .milliseconds(150))
        #expect(close(sprite.zRotation, -0.7))
        scene.advance(by: .milliseconds(250))
        #expect(close(sprite.position.x, -45))
        scene.advance(by: .milliseconds(260))
        #expect(close(sprite.position.x, -95) && !sprite.hasActions)
    }

    @Test func groupsAndRepeatsRunTheirActionsReversed() {
        let (scene, sprite) = sprite()
        sprite.run(Action.group([.move(by: [100, 0], duration: .milliseconds(500)),
                                 .rotate(by: 1, duration: .seconds(1))]).reversed())
        scene.advance(by: .milliseconds(250))
        #expect(close(sprite.position.x, -45) && close(sprite.zRotation, 0.05))
        let (repeatScene, repeated) = self.sprite()
        repeated.run(Action.repeat(.move(by: [10, 0], duration: .milliseconds(250)), count: 3).timingMode(.easeIn).reversed())
        for x: Float in [-5, -15, -25] {
            repeatScene.advance(by: .milliseconds(250))
            #expect(close(repeated.position.x, x))
        }
        let (foreverScene, forever) = self.sprite()
        forever.run(Action.repeatForever(.move(by: [1, 0], duration: .seconds(1))).reversed())
        foreverScene.advance(by: .milliseconds(2500))
        #expect(close(forever.position.x, 2.5))
    }

    @Test func pathsAreFollowedBackwards() {
        var path = Path()
        path.move(to: [10, 10])
        path.addLine(to: [110, 10])
        path.addLine(to: [110, 110])
        let expected: [(Bool, [Vector2])] = [
            (true, [[5, -43], [5, -93], [-45, -93], [-95, -93]]),
            (false, [[110, 60], [110, 10], [60, 10], [10, 10]]),
        ]
        for (asOffset, points) in expected {
            let (scene, sprite) = sprite()
            sprite.run(Action.follow(path, asOffset: asOffset, orientToPath: true, duration: .seconds(1)).reversed())
            for (index, point) in points.enumerated() {
                scene.advance(by: .milliseconds(250))
                #expect(close(sprite.position, point, within: 0.01), "offset \(asOffset) step \(index)")
                #expect(close(sprite.zRotation, index < 2 ? -.pi : .pi / 2))
            }
        }
    }

    @Test func hidingSwapsAndRunningOnAChildRunsReversed() {
        let scene = Scene(size: [10, 10])
        let node = Node(), child = Node(), hidden = Node()
        child.name = "child"
        hidden.isHidden = true
        node.addChild(child)
        scene.addChild(node)
        scene.addChild(hidden)
        node.run(Action.hide.reversed())
        hidden.run(Action.unhide.reversed())
        node.run(Action.run(.move(by: [10, 20], duration: .seconds(1)), onChildWithName: "child").reversed())
        scene.advance(by: .milliseconds(1))
        scene.advance(by: .seconds(1))
        #expect(!node.isHidden && hidden.isHidden)
        #expect(close(child.position, [-10, -20]))
    }

    @Test func othersAreUnchanged() {
        let actions: [Action] = [
            .wait(for: .seconds(1)), .run { _ in }, .customAction(duration: .seconds(1)) { _, _ in },
            .removeFromParent(), .play(), .changeVolume(by: 0.3, duration: .seconds(1)),
            .applyImpulse([3, 4], duration: .seconds(1)), .applyAngularImpulse(2, duration: .seconds(1)),
            .changeMass(by: 2, duration: .seconds(1)), .changeCharge(to: 2, duration: .seconds(1)),
            .reach(to: [1, 2], rootNode: nil, duration: .seconds(1)),
        ]
        for action in actions {
            #expect(action.reversed().description == action.description)
            #expect(action.reversed().duration == action.duration)
        }
        let (scene, sprite) = sprite()
        sprite.run(Action.applyImpulse([3, 4], duration: .seconds(1)).timingMode(.easeOut).reversed())
        #expect(sprite.hasActions)
        scene.advance(by: .seconds(2))
    }
}
