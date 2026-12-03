//
//  ClipRegion.swift
//  SpriteCore
//

/// Point with a texture coordinate, used while clipping geometry.
struct ClipPoint: Equatable {
    var position: Vector2
    var texCoord: Vector2
}

/// Disjoint union of convex polygons that limits where geometry is drawn.
///
/// Polygons are in world space and may use either winding. Geometry is clipped
/// on the CPU, so masking works with every ``SpriteRenderBackend``. Pieces of
/// one region should not overlap, or geometry covered by both is drawn twice.
public struct ClipRegion: Equatable, Sendable {

    public var polygons: [[Vector2]]

    public init(polygons: [[Vector2]]) {
        self.polygons = polygons.filter { $0.count >= 3 }
    }

    /// Region covering nothing.
    public static let empty = ClipRegion(polygons: [])

    public var isEmpty: Bool {
        polygons.isEmpty
    }

    /// Area shared by both regions.
    public func intersection(with other: ClipRegion) -> ClipRegion {
        var result: [[Vector2]] = []
        for a in polygons {
            let subject = a.map { ClipPoint(position: $0, texCoord: .zero) }
            for b in other.polygons {
                let clipped = Self.clip(subject, to: b)
                if clipped.count >= 3 { result.append(clipped.map { $0.position }) }
            }
        }
        return ClipRegion(polygons: result)
    }

    /// Pieces of a convex polygon that fall inside the region, with texture coordinates interpolated.
    func clip(_ subject: [ClipPoint]) -> [[ClipPoint]] {
        polygons.compactMap { polygon in
            let clipped = Self.clip(subject, to: polygon)
            return clipped.count >= 3 ? clipped : nil
        }
    }

    /// Sutherland–Hodgman clip of a convex polygon against a convex polygon.
    static func clip(_ subject: [ClipPoint], to clip: [Vector2]) -> [ClipPoint] {
        guard clip.count >= 3 else { return [] }
        let orientation: Float = signedArea(clip) >= 0 ? 1 : -1
        var output = subject
        for index in clip.indices {
            guard !output.isEmpty else { return [] }
            let a = clip[index]
            let b = clip[(index + 1) % clip.count]
            let edge = b - a
            func distance(_ point: Vector2) -> Float {
                orientation * (edge.x * (point.y - a.y) - edge.y * (point.x - a.x))
            }
            let input = output
            output = []
            for current in input.indices {
                let start = input[(current + input.count - 1) % input.count]
                let end = input[current]
                let startDistance = distance(start.position)
                let endDistance = distance(end.position)
                if endDistance >= 0 {
                    if startDistance < 0 { output.append(crossing(start, end, startDistance, endDistance)) }
                    output.append(end)
                } else if startDistance >= 0 {
                    output.append(crossing(start, end, startDistance, endDistance))
                }
            }
        }
        return output
    }

    private static func crossing(_ start: ClipPoint, _ end: ClipPoint, _ startDistance: Float, _ endDistance: Float) -> ClipPoint {
        let t = startDistance / (startDistance - endDistance)
        return ClipPoint(
            position: start.position + (end.position - start.position) * t,
            texCoord: start.texCoord + (end.texCoord - start.texCoord) * t
        )
    }

    static func signedArea(_ points: [Vector2]) -> Float {
        var area: Float = 0
        for index in points.indices {
            let a = points[index]
            let b = points[(index + 1) % points.count]
            area += a.x * b.y - b.x * a.y
        }
        return area / 2
    }
}
