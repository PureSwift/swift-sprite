//
//  LinearMapTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

/// A node's extra linear map, which shows a node turned about x or y from the front.
@MainActor @Suite struct LinearMapTests {

    @Test func linearMapActsBeforeScaleRotationAndPosition() {
        let node = Node()
        node.position = [10, 20]
        node.scale = [2, 3]
        // Maps (1, 0) to (0.5, 0.25) and (0, 1) to (0, 1).
        node.linearMap = Matrix3x3(SIMD3(0.5, 0.25, 0), SIMD3(0, 1, 0), SIMD3(0, 0, 1))
        #expect(approx(node.localMatrix.transform(point: [1, 0]), [11, 20.75]))
        #expect(approx(node.localMatrix.transform(point: [0, 1]), [10, 23]))
    }

    @Test func linearMapGivesChildrenAndFramesTheShear() {
        let parent = Node(), child = Sprite(color: .white, size: [10, 10])
        parent.addChild(child)
        // x' = x + y, y' = y
        parent.linearMap = Matrix3x3(SIMD3(1, 0, 0), SIMD3(1, 1, 0), SIMD3(0, 0, 1))
        child.position = [0, 4]
        #expect(approx(child.convert(.zero, to: parent), [0, 4]))
        #expect(approx(parent.convert(.zero, to: child), [0, -4]))
        // The child's world position is the shear of its position.
        #expect(approx(child.worldMatrix.transform(point: .zero), [4, 4]))
        // A 10 by 10 box at (0, 4) spans y in -1 ... 9 and, sheared, x in -6 ... 14.
        let frame = parent.calculateAccumulatedFrame()
        #expect(approx(frame.width, 20) && approx(frame.height, 10))
    }

    @Test func identityLinearMapChangesNothing() {
        let node = Node()
        node.position = [3, 4]
        node.zRotation = 0.5
        node.scale = [2, 2]
        #expect(node.localMatrix == node.transform.matrix)
    }
}
