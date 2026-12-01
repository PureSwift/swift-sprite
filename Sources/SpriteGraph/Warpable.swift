//
//  Warpable.swift
//  SpriteGraph
//

import SpriteCore

/// A node whose image a ``WarpGeometryGrid`` can distort, like SpriteKit's `SKWarpable`:
/// ``Sprite`` and ``EffectNode``.
@MainActor public protocol Warpable: AnyObject {

    /// The grid distorting the node's image, or `nil` to draw it as it is.
    var warpGeometry: WarpGeometryGrid? { get set }

    /// How finely each grid cell is drawn: it is cut into `2^subdivisionLevels` pieces each
    /// way, at most 8. SpriteKit's default is 2.
    var subdivisionLevels: Int { get set }
}
