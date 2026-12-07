//
//  CropNode.swift
//  SpriteGraph
//

import SpriteCore

/// Node that draws its children only where ``maskNode`` has geometry.
///
/// The mask is positioned in the crop node's coordinate space and is not a child.
/// Masking is geometric: every visible quad or polygon the mask draws becomes part
/// of the visible region, and texture alpha is ignored. Mask geometry should not
/// overlap, or content under the overlap is drawn twice. Without a mask, children
/// draw unclipped.
@export(interface)
open class CropNode: Node {

    public var maskNode: Node?

    public override init() {
        super.init()
    }

    @export(interface)
    override func render(into context: inout RenderContext, parentTransform: Matrix3x3, parentAlpha: Float, parentZ: Float) {
        guard !isHidden else { return }
        let world = parentTransform * localMatrix
        let enclosingClip = context.clip
        let region = maskRegion(world: world)
        context.clip = enclosingClip.map { region?.intersection(with: $0) ?? $0 } ?? region
        defer { context.clip = enclosingClip }
        super.render(into: &context, parentTransform: parentTransform, parentAlpha: parentAlpha, parentZ: parentZ)
    }

    /// World-space region covered by the mask's visible geometry, or `nil` without a mask.
    private func maskRegion(world: Matrix3x3) -> ClipRegion? {
        guard let maskNode else { return nil }
        var scratch = RenderContext(batcher: SpriteBatcher())
        maskNode.render(into: &scratch, parentTransform: world, parentAlpha: 1, parentZ: 0)
        let frame = scratch.batcher.makeFrame()
        var polygons: [[Vector2]] = []
        for batch in frame.batches {
            var index = batch.indexRange.lowerBound
            while index + 2 < batch.indexRange.upperBound {
                polygons.append((0 ..< 3).map { frame.vertices[Int(frame.indices[index + $0])].position })
                index += 3
            }
        }
        return ClipRegion(polygons: polygons)
    }
}
