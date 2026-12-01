//
//  WarpGeometryGrid.swift
//  SpriteCore
//

/// A grid that distorts an image, like SpriteKit's `SKWarpGeometryGrid`: each grid point
/// takes the image at its source position to its destination position.
///
/// Positions are fractions of the image, with y running up. Points are listed row by row from
/// the bottom row, left to right: `(columns + 1) * (rows + 1)` of them.
public struct WarpGeometryGrid: Hashable, Sendable {

    public let columns: Int

    public let rows: Int

    public private(set) var sourcePositions: [Vector2]

    public private(set) var destinationPositions: [Vector2]

    /// A grid that leaves the image as it is.
    public init(columns: Int = 1, rows: Int = 1) {
        let columns = max(1, columns), rows = max(1, rows)
        let positions = (0 ... rows).flatMap { row in
            (0 ... columns).map { column in Vector2(Float(column) / Float(columns), Float(row) / Float(rows)) }
        }
        self.columns = columns
        self.rows = rows
        sourcePositions = positions
        destinationPositions = positions
    }

    /// A grid with the given positions, or `nil` if either has the wrong number of points.
    public init?(columns: Int, rows: Int, sourcePositions: [Vector2], destinationPositions: [Vector2]) {
        let count = (columns + 1) * (rows + 1)
        guard columns >= 1, rows >= 1, sourcePositions.count == count, destinationPositions.count == count else {
            return nil
        }
        self.columns = columns
        self.rows = rows
        self.sourcePositions = sourcePositions
        self.destinationPositions = destinationPositions
    }

    public var vertexCount: Int { (columns + 1) * (rows + 1) }

    /// A copy with new destination positions, or `nil` if there are the wrong number of them.
    public func replacingDestinationPositions(_ positions: [Vector2]) -> WarpGeometryGrid? {
        WarpGeometryGrid(columns: columns, rows: rows, sourcePositions: sourcePositions, destinationPositions: positions)
    }

    /// The grid a fraction of the way to another of the same size, or `nil` if the sizes differ.
    public func interpolated(to other: WarpGeometryGrid, fraction: Float) -> WarpGeometryGrid? {
        guard columns == other.columns, rows == other.rows else { return nil }
        func mix(_ a: [Vector2], _ b: [Vector2]) -> [Vector2] {
            zip(a, b).map { $0 + ($1 - $0) * fraction }
        }
        return WarpGeometryGrid(columns: columns, rows: rows, sourcePositions: mix(sourcePositions, other.sourcePositions),
            destinationPositions: mix(destinationPositions, other.destinationPositions))
    }

    /// The warped image as triangles, three corners each: where each corner goes and where in
    /// the image it comes from, as fractions with y up.
    ///
    /// As measured from SpriteKit, each grid cell is cut into `2^levels` by `2^levels` pieces,
    /// at most 8 by 8, whose corners are interpolated bilinearly between the cell's corners;
    /// each piece is split from its lower left corner to its upper right.
    public func triangles(subdivisionLevels levels: Int) -> [(destination: Vector2, source: Vector2)] {
        let pieces = 1 << max(0, min(levels, 3))
        let across = columns * pieces, up = rows * pieces
        func point(_ positions: [Vector2], _ i: Int, _ j: Int) -> Vector2 {
            let column = min(i / pieces, columns - 1), row = min(j / pieces, rows - 1)
            let u = Float(i - column * pieces) / Float(pieces), v = Float(j - row * pieces) / Float(pieces)
            let width = columns + 1
            let a = positions[row * width + column], b = positions[row * width + column + 1]
            let c = positions[(row + 1) * width + column], d = positions[(row + 1) * width + column + 1]
            return (a + (b - a) * u) * (1 - v) + (c + (d - c) * u) * v
        }
        var corners: [(Vector2, Vector2)] = []
        corners.reserveCapacity((across + 1) * (up + 1))
        for j in 0 ... up {
            for i in 0 ... across {
                corners.append((point(destinationPositions, i, j), point(sourcePositions, i, j)))
            }
        }
        var triangles: [(destination: Vector2, source: Vector2)] = []
        triangles.reserveCapacity(across * up * 6)
        for j in 0 ..< up {
            for i in 0 ..< across {
                let a = corners[j * (across + 1) + i], b = corners[j * (across + 1) + i + 1]
                let c = corners[(j + 1) * (across + 1) + i + 1], d = corners[(j + 1) * (across + 1) + i]
                triangles.append(contentsOf: [a, b, c, a, c, d].map { (destination: $0.0, source: $0.1) })
            }
        }
        return triangles
    }
}
