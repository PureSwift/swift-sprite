//
//  Node+HitTest.swift
//  SpriteGraph
//

import SpriteCore

extension Node {

    /// The node that receives a touch or mouse event at `point`, in this node's coordinate
    /// space: the topmost visible descendant that contains the point and has
    /// ``isUserInteractionEnabled``, in the order of ``nodes(at:)`` (higher z first, then
    /// later in drawing order, children before parents). Nodes that don't accept input are
    /// passed over, hidden nodes and those with an alpha of 0 are skipped with their
    /// descendants, and when no descendant takes the event, this node does if it accepts
    /// input, as a scene does. Returns `nil` when nothing does.
    public func hitTest(_ point: Vector2) -> Node? {
        nodes(at: point).first { $0.isUserInteractionEnabled }
            ?? (isUserInteractionEnabled ? self : nil)
    }
}

extension Scene {

    /// The node that receives an event at `point`, a position in the viewport in pixels (Y
    /// down) as of the last frame made; see ``Node/hitTest(_:)``.
    public func hitTest(atViewPoint point: Vector2) -> Node? {
        hitTest(convertPoint(fromView: point))
    }
}
