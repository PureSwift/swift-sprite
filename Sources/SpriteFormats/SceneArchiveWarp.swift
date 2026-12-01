//
//  SceneArchiveWarp.swift
//  SpriteFormats
//

import SpriteCore

extension KeyedArchive {

    /// An archived `SKWarpGeometryGrid`, whose positions are arrays of two numbers.
    func warpGrid(_ value: PropertyValue?) throws -> WarpGeometryGrid {
        let fields = try dictionary(value)
        guard try className(fields) == "SKWarpGeometryGrid" else { throw SceneArchiveError.unsupported("Warp geometry class") }
        let columns = try number(fields["_numberOfColumns"], default: 0)
        let rows = try number(fields["_numberOfRows"], default: 0)
        guard columns >= 1, rows >= 1, columns <= 1024, rows <= 1024, columns.rounded() == columns, rows.rounded() == rows,
              (columns + 1) * (rows + 1) <= 65536 else {
            throw SceneArchiveError.invalid("Invalid warp grid size")
        }
        func positions(_ key: String) throws -> [Vector2] {
            try array(fields[key]).map { point in
                let components = try array(point).map { try number($0, default: .nan) }
                guard components.count == 2, components.allSatisfy(\.isFinite) else {
                    throw SceneArchiveError.invalid("Invalid warp grid position")
                }
                return Vector2(components[0], components[1])
            }
        }
        guard let grid = WarpGeometryGrid(columns: Int(columns), rows: Int(rows),
            sourcePositions: try positions("_sourcePositions"), destinationPositions: try positions("_destPositions")) else {
            throw SceneArchiveError.invalid("Warp grid has the wrong number of positions")
        }
        return grid
    }
}
