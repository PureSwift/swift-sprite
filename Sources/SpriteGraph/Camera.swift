//
//  Camera.swift
//  SpriteGraph
//

import SpriteCore

/// Node whose position, rotation and scale determine the visible region of a ``Scene``.
///
/// When set as ``Scene/camera`` the camera's position is placed at the center of the
/// view. Scaling the camera up zooms out. Children of the camera act as a HUD.
@export(interface)
open class Camera: Node {

    /// Scene-space region visible through the camera for the scene's current size.
    public var visibleRect: Rect? {
        guard let scene else { return nil }
        let half = scene.size * 0.5
        return Rect(origin: -half, size: scene.size).applying(worldMatrix)
    }

    /// Whether `node`'s frame overlaps or touches the visible region, like SpriteKit's
    /// `contains(_:)`.
    ///
    /// As in SpriteKit, the node's own ``Node/frame`` counts, not its children's, so a node
    /// that draws nothing is never contained, while hidden nodes and the camera's own children
    /// are.
    public func contains(_ node: Node) -> Bool {
        guard let visibleRect, let parent = node.parent, node.scene === scene else { return false }
        return visibleRect.touches(node.frame.applying(parent.worldMatrix))
    }

    /// The scene's nodes that ``contains(_:)`` holds for, in drawing order, like SpriteKit's
    /// `containedNodeSet()`. The camera itself isn't included.
    public func containedNodes() -> [Node] {
        guard let scene else { return [] }
        var nodes = [Node]()
        scene.enumerateDescendants { node, _ in
            if node !== self, contains(node) { nodes.append(node) }
        }
        return nodes
    }
}
