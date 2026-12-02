//
//  NodeQueryTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

/// Points and frames, against SpriteKit's `nodes(at:)`, `atPoint(_:)`, `contains(_:)`,
/// `intersects(_:)` and its camera's `containedNodeSet()`.
@MainActor @Suite struct NodeQueryTests {

    private func sprite(_ name: String, _ position: Vector2, _ size: Vector2 = [20, 20], z: Float = 0) -> Sprite {
        let sprite = Sprite(color: .red, size: size)
        sprite.name = name
        sprite.position = position
        sprite.zPosition = z
        return sprite
    }

    private func group(_ name: String, _ position: Vector2, _ children: Node...) -> Node {
        let node = Node()
        node.name = name
        node.position = position
        for child in children { node.addChild(child) }
        return node
    }

    private func names(_ nodes: [Node]) -> [String?] { nodes.map(\.name) }

    @Test func nodesAtAPointAreTopmostFirst() {
        let scene = Scene(size: [200, 200])
        scene.name = "scene"
        let a = sprite("a", .zero)
        a.addChild(sprite("a.child", [2, 0], [4, 4]))
        for node in [a, sprite("b", [5, 0]), sprite("c", [-5, 0], z: -1)] { scene.addChild(node) }
        let hidden = sprite("hidden", .zero, z: 10)
        hidden.isHidden = true
        let clear = sprite("clear", .zero, z: 9)
        clear.alpha = 0
        let hiddenParent = group("hiddenParent", [-60, 0], sprite("hp.kid", .zero))
        hiddenParent.isHidden = true
        for node in [hidden, clear, group("empty", [1, 0]), group("group", [60, 0], sprite("g.kid", .zero)), hiddenParent] {
            scene.addChild(node)
        }
        #expect(names(scene.nodes(at: [0, 0])) == ["b", "a.child", "a", "c"])
        #expect(names(scene.nodes(at: [13, 0])) == ["b"])
        #expect(names(scene.nodes(at: [-13, 0])) == ["c"])
        #expect(names(scene.nodes(at: [60, 0])) == ["g.kid", "group"])
        #expect(names(scene.nodes(at: [1, 0])) == ["empty", "b", "a.child", "a", "c"])
        #expect(names(scene.nodes(at: [10, 10])) == ["b", "a"])
        #expect(scene.nodes(at: [-60, 0]).isEmpty && scene.nodes(at: [100, 100]).isEmpty)
        #expect(scene.atPoint([0, 0]).name == "b" && scene.atPoint([60, 0]).name == "g.kid")
        #expect(scene.atPoint([-60, 0]) === scene && scene.atPoint([100, 100]) === scene)
        // In the receiver's own coordinates.
        #expect(scene.childNode(withName: "group")?.atPoint(.zero).name == "g.kid" && a.atPoint([90, 0]) === a)
    }

    @Test func depthAddsUpAndTransparencyHidesSubtrees() {
        let scene = Scene(size: [400, 400])
        let parent = sprite("zparent", [-100, 0], z: 5)
        parent.addChild(sprite("zp.kidlow", .zero, z: -10))
        scene.addChild(parent)
        scene.addChild(sprite("mid", [-100, 0]))
        #expect(names(scene.nodes(at: [-100, 0])) == ["zparent", "mid", "zp.kidlow"])
        let invisible = sprite("alpha0parent", [0, 100])
        invisible.alpha = 0
        invisible.addChild(sprite("ap.kid", .zero))
        let faint = sprite("faint", [100, 100])
        faint.alpha = 0.001
        let clearColor = Sprite(color: Color(red: 0, green: 0, blue: 0, alpha: 0), size: [10, 10])
        clearColor.name = "clearColor"
        clearColor.position = [100, -100]
        for node in [invisible, faint, clearColor] { scene.addChild(node) }
        #expect(scene.nodes(at: [0, 100]).isEmpty)
        #expect(names(scene.nodes(at: [100, 100])) == ["faint"])
        #expect(names(scene.nodes(at: [100, -100])) == ["clearColor"])
    }

    @Test func containingUsesTheAccumulatedBoundingBox() {
        let scene = Scene(size: [400, 300])
        let a = sprite("a", .zero)
        a.addChild(sprite("a.far", [40, 0]))
        let pair = group("group", [0, 80], sprite("g1", [-30, 0]), sprite("g2", [30, 0]))
        let turned = sprite("rot", [0, -100], [40, 4])
        turned.zRotation = .pi / 4
        for node in [a, pair, turned] { scene.addChild(node) }
        #expect(names(scene.nodes(at: [40, 0])) == ["a.far", "a"])
        #expect(names(scene.nodes(at: [25, 0])) == ["a"])
        #expect(names(scene.nodes(at: [0, 80])) == ["group"] && scene.nodes(at: [0, 95]).isEmpty)
        // The corner of a turned bar's bounding box, off the bar itself.
        #expect(names(scene.nodes(at: [12, -100])) == ["rot"])
        #expect(a.contains([40, 0]) && a.contains([25, 0]) && pair.contains([0, 80]) && turned.contains([12, -100]))
        #expect(group("empty", [1, 0]).contains([1, 0]) && !group("empty", [1, 0]).contains([1.5, 0]))
        let flat = sprite("flat", .zero, [0, 10])
        scene.addChild(flat)
        #expect(scene.nodes(at: .zero).contains { $0 === flat })
    }

    @Test func framesIntersectWhenTheyTouch() {
        let scene = Scene(size: [400, 400])
        let r1 = sprite("r1", .zero), r2 = sprite("r2", [20, 0]), r3 = sprite("r3", [20.5, 0])
        let r4 = sprite("r4", [26, 26])
        r4.zRotation = .pi / 4
        let r5 = sprite("r5", [-90, 0])
        let parent = group("par", [100, 0], r5)
        let big = group("big", [200, 0], sprite("bigkid", [-180, 0]))
        let empty = group("empty", [5, 5])
        let hidden = sprite("hid", .zero)
        hidden.isHidden = true
        for node in [r1, r2, r3, r4, parent, big, empty, hidden] { scene.addChild(node) }
        let lone = sprite("lone", .zero)
        #expect(r1.intersects(r2) && !r1.intersects(r3) && !r1.intersects(r4) && r1.intersects(r5))
        #expect(!r1.intersects(big) && !r1.intersects(parent) && !r1.intersects(empty))
        #expect(r1.intersects(hidden) && r1.intersects(lone) && lone.intersects(r1) && r1.intersects(r1))
        #expect(r1.intersects(scene) && scene.intersects(r1))
        #expect(!sprite("flat", .zero, [0, 10]).intersects(r1))
    }

    @Test func scenesFrameTheirAnchoredRectangle() {
        let scene = Scene(size: [400, 300])
        scene.anchorPoint = [0.5, 0.5]
        let touching = sprite("touching", [205, 0]), beyond = sprite("beyond", [211, 0])
        scene.addChild(touching)
        scene.addChild(beyond)
        #expect(scene.frame == Rect(x: -200, y: -150, width: 400, height: 300))
        #expect(scene.calculateAccumulatedFrame() == Rect(x: -200, y: -150, width: 421, height: 300))
        #expect(touching.intersects(scene) && !beyond.intersects(scene))
    }

    @Test func camerasContainNodesByTheirOwnFrames() {
        let scene = Scene(size: [400, 300])
        let camera = Camera()
        camera.name = "cam"
        scene.addChild(camera)
        scene.camera = camera
        let hud = sprite("hud", .zero)
        camera.addChild(hud)
        let hidden = sprite("hidden", .zero)
        hidden.isHidden = true
        let nested = sprite("nestedParent", [-100, 0])
        nested.addChild(sprite("nestedKid", [10, 0]))
        let far = group("g", [500, 0], sprite("gkid", [-400, 0]))
        let nodes = [sprite("inside", [100, 0]), sprite("edge", [210, 0]), sprite("out", [211, 0]), far, nested,
                     hidden, group("emptyIn", .zero)]
        for node in nodes { scene.addChild(node) }
        #expect(Set(camera.containedNodes().compactMap(\.name))
                == ["edge", "gkid", "hidden", "hud", "inside", "nestedKid", "nestedParent"])
        #expect(!camera.contains(far) && !camera.contains(nodes[6]) && camera.contains(hud))
        camera.scale = [2, 2]
        #expect(Set(camera.containedNodes().compactMap(\.name))
                == ["edge", "gkid", "hidden", "hud", "inside", "nestedKid", "nestedParent", "out"])
        #expect(!camera.contains(sprite("loose", .zero)))
    }
}
