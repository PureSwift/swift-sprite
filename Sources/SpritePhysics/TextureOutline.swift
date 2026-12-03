//
//  TextureOutline.swift
//  SpritePhysics
//

import Physics2D
import SpriteCore

public extension PhysicsShape {

    /// Convex polygons covering the pixels of an image whose alpha is above a threshold, like
    /// `SKPhysicsBody(texture:alphaThreshold:size:)`.
    ///
    /// As in SpriteKit, the outline of the largest solid region is traced through the centers
    /// of its edge pixels, and holes are filled. It is simplified to within `tolerance` pixels
    /// and split into convex polygons that Box2D accepts. The image is centered on the origin
    /// and scaled to `size`; like SpriteKit's, the outline sits half a pixel left of and below
    /// the pixels it traces.
    ///
    /// - Parameters:
    ///   - alphaThreshold: Pixels with alpha above this (0–1) are solid.
    ///   - tolerance: How far, in pixels, the simplified outline may stray from the traced one.
    /// - Returns: `nil` when no pixel is solid.
    init?(outlineOf image: PixelBuffer, alphaThreshold: Float = 0, size: Vector2? = nil, tolerance: Float = 1) {
        let size = size ?? image.size
        guard image.width > 0, image.height > 0, size.x > 0, size.y > 0 else { return nil }
        let scale = Vector2(size.x / Float(image.width), size.y / Float(image.height))
        // SpriteKit centers a pixel at its column minus half the width, and at half the height
        // minus one minus its row: half a pixel left of and below the image's center.
        let origin = Vector2(Float(image.width), Float(image.height)) / 2 + 0.5
        guard let outline = TextureOutline.outline(of: image, alphaThreshold: alphaThreshold) else { return nil }
        // Pixel rows run downward; the body's y axis runs up.
        let points = TextureOutline.simplified(outline, tolerance: tolerance).map {
            Vector2($0.x - origin.x, origin.y - 1 - $0.y) * scale
        }
        let pieces = TextureOutline.convexPieces(of: points, maxVertices: Int(B2_MAX_POLYGON_VERTICES))
        guard !pieces.isEmpty else { return nil }
        self = .compound(pieces.map(PhysicsShape.polygon))
    }
}

public extension PhysicsBody {

    /// A body covering the solid pixels of an image, like `SKPhysicsBody(texture:alphaThreshold:size:)`.
    /// Returns `nil` when no pixel is solid.
    convenience init?(outlineOf image: PixelBuffer, alphaThreshold: Float = 0, size: Vector2? = nil) {
        guard let shape = PhysicsShape(outlineOf: image, alphaThreshold: alphaThreshold, size: size) else { return nil }
        self.init(shape: shape)
    }
}

enum TextureOutline {

    /// The outline of the largest solid region, through the centers of its edge pixels, in
    /// pixel coordinates (y down), as SpriteKit traces textures. Holes are ignored.
    static func outline(of image: PixelBuffer, alphaThreshold: Float) -> [Vector2]? {
        outlines(of: image, alphaThreshold: alphaThreshold)
            .map { $0.map { Vector2(Float($0.x), Float($0.y)) } }
            .max { abs(signedArea($0)) < abs(signedArea($1)) }
            .map(insetToPixelCenters)
            .flatMap { abs(signedArea($0)) > 1e-6 ? $0 : nil }
    }

    struct Corner: Hashable {
        var x: Int, y: Int
    }

    /// Outer outlines of the solid regions along pixel edges, clockwise on screen, with a
    /// vertex only where the outline turns.
    static func outlines(of image: PixelBuffer, alphaThreshold: Float) -> [[Corner]] {
        let width = image.width, height = image.height
        let threshold = max(0, min(1, alphaThreshold)) * 255
        var mask = [Bool](repeating: false, count: width * height)
        for index in mask.indices { mask[index] = Float(image.pixels[index * 4 + 3]) > threshold }
        func solid(_ x: Int, _ y: Int) -> Bool {
            x >= 0 && y >= 0 && x < width && y < height && mask[y * width + x]
        }
        // Directed boundary edges between solid and clear pixels, keyed by their start corner.
        // Around a lone pixel they run (x+1, y) → (x, y) → (x, y+1) → (x+1, y+1).
        var outgoing: [Corner: [Corner]] = [:]
        var starts: [Corner] = []
        func edge(_ from: Corner, _ to: Corner) {
            if outgoing[from] == nil { starts.append(from) }
            outgoing[from, default: []].append(to)
        }
        for y in 0 ..< height {
            for x in 0 ..< width where mask[y * width + x] {
                if !solid(x, y - 1) { edge(Corner(x: x + 1, y: y), Corner(x: x, y: y)) }
                if !solid(x - 1, y) { edge(Corner(x: x, y: y), Corner(x: x, y: y + 1)) }
                if !solid(x, y + 1) { edge(Corner(x: x, y: y + 1), Corner(x: x + 1, y: y + 1)) }
                if !solid(x + 1, y) { edge(Corner(x: x + 1, y: y + 1), Corner(x: x + 1, y: y)) }
            }
        }
        var loops: [[Corner]] = []
        for start in starts where outgoing[start] != nil {
            var loop: [Corner] = []
            var current = start
            var direction = (x: 0, y: 0)
            while var exits = outgoing[current], !exits.isEmpty {
                // Where two regions touch only at a corner, turn so that each region keeps its
                // own outline: the exit turned a quarter from the way in, as around a lone pixel.
                var choice = 0
                if exits.count > 1 {
                    let preferred = (x: direction.y, y: -direction.x)
                    choice = exits.firstIndex { ($0.x - current.x, $0.y - current.y) == preferred } ?? 0
                }
                let next = exits.remove(at: choice)
                outgoing[current] = exits.isEmpty ? nil : exits
                let turn = (x: next.x - current.x, y: next.y - current.y)
                if turn != direction { loop.append(current) }
                direction = turn
                current = next
            }
            // The start is a vertex only if the outline turns there.
            if loop.count > 1, (loop[1].x - loop[0].x).signum() == direction.x,
               (loop[1].y - loop[0].y).signum() == direction.y {
                loop.removeFirst()
            }
            // Outer outlines run clockwise on screen (negative area with y down); holes the other way.
            if loop.count >= 4, signedArea(loop.map { Vector2(Float($0.x), Float($0.y)) }) < 0 {
                loops.append(loop)
            }
        }
        return loops
    }

    /// Moves an axis-aligned outline half a pixel inward, through the centers of its pixels.
    static func insetToPixelCenters(_ points: [Vector2]) -> [Vector2] {
        points.indices.map { index in
            let previous = points[(index + points.count - 1) % points.count]
            let point = points[index], next = points[(index + 1) % points.count]
            // Inside lies to the left of each edge on screen: (dy, -dx) for direction (dx, dy).
            func inward(_ from: Vector2, _ to: Vector2) -> Vector2 {
                let d = to - from
                let unit = Vector2(d.x == 0 ? 0 : (d.x > 0 ? 1 : -1), d.y == 0 ? 0 : (d.y > 0 ? 1 : -1))
                return Vector2(unit.y, -unit.x)
            }
            return point + (inward(previous, point) + inward(point, next)) * 0.5
        }
    }

    /// Twice the signed area, positive when counter-clockwise in a y-up frame.
    static func signedArea(_ points: [Vector2]) -> Float {
        var area: Float = 0
        for index in points.indices {
            let a = points[index], b = points[(index + 1) % points.count]
            area += a.x * b.y - b.x * a.y
        }
        return area
    }

    /// Douglas–Peucker simplification of a closed outline, keeping at least a triangle.
    static func simplified(_ points: [Vector2], tolerance: Float) -> [Vector2] {
        guard points.count > 3, tolerance > 0 else { return points }
        // Split the loop at the vertex farthest from the first, and simplify both halves.
        let far = points.indices.max { length(points[$0] - points[0]) < length(points[$1] - points[0]) }!
        func reduce(_ chain: ArraySlice<Vector2>, into result: inout [Vector2]) {
            // Appends the chain's simplified vertices, all but its last.
            guard chain.count > 2, let first = chain.first, let last = chain.last else {
                result.append(contentsOf: chain.dropLast())
                return
            }
            let line = last - first
            let span = length(line)
            var farthest = chain.startIndex, distance: Float = 0
            for index in chain.indices.dropFirst().dropLast() {
                let offset = chain[index] - first
                let d = span > 0 ? abs(cross(line, offset)) / span : length(offset)
                if d > distance { distance = d; farthest = index }
            }
            guard distance > tolerance else {
                result.append(first)
                return
            }
            reduce(chain[chain.startIndex ... farthest], into: &result)
            reduce(chain[farthest ..< chain.endIndex], into: &result)
        }
        let closed = points + [points[0]]
        var result: [Vector2] = []
        reduce(closed[0 ... far], into: &result)
        reduce(closed[far ..< closed.endIndex], into: &result)
        return result.count >= 3 && abs(signedArea(result)) > 1e-6 ? result : points
    }

    /// Convex polygons covering a simple polygon: ear-clipping triangles, merged across shared
    /// diagonals while the result stays convex and within `maxVertices`.
    static func convexPieces(of polygon: [Vector2], maxVertices: Int) -> [[Vector2]] {
        var points = polygon
        if signedArea(points) < 0 { points.reverse() }
        guard points.count >= 3 else { return [] }
        // Pieces hold vertex indices; each directed edge belongs to at most one piece.
        var pieces: [[Int]?] = triangulate(points).map { Optional($0) }
        struct Edge: Hashable { var from: Int, to: Int }
        var owner: [Edge: Int] = [:]
        for (index, piece) in pieces.enumerated() {
            for (a, b) in zip(piece!, piece!.dropFirst() + [piece![0]]) { owner[Edge(from: a, to: b)] = index }
        }
        func isConvex(_ indices: [Int]) -> Bool {
            indices.indices.allSatisfy { index in
                let p = points[indices[(index + indices.count - 1) % indices.count]]
                let q = points[indices[index]], r = points[indices[(index + 1) % indices.count]]
                return cross(q - p, r - q) >= -1e-6
            }
        }
        var merged = true
        while merged {
            merged = false
            for index in pieces.indices {
                guard var piece = pieces[index] else { continue }
                var position = 0
                while position < piece.count {
                    let a = piece[position], b = piece[(position + 1) % piece.count]
                    guard let other = owner[Edge(from: b, to: a)], other != index, let neighbor = pieces[other],
                          piece.count + neighbor.count - 2 <= maxVertices,
                          let start = neighbor.firstIndex(of: a) else {
                        position += 1
                        continue
                    }
                    // Splice the neighbor in place of the shared edge: a, then its vertices
                    // after a up to b.
                    var union = Array(piece[...position])
                    for step in 1 ..< neighbor.count - 1 { union.append(neighbor[(start + step) % neighbor.count]) }
                    union.append(contentsOf: piece[(position + 1)...])
                    guard isConvex(union) else {
                        position += 1
                        continue
                    }
                    owner[Edge(from: a, to: b)] = nil
                    owner[Edge(from: b, to: a)] = nil
                    for (p, q) in zip(neighbor, neighbor.dropFirst() + [neighbor[0]]) where owner[Edge(from: p, to: q)] == other {
                        owner[Edge(from: p, to: q)] = index
                    }
                    pieces[other] = nil
                    piece = union
                    merged = true
                }
                pieces[index] = piece
            }
        }
        return pieces.compactMap { $0.map { $0.map { points[$0] } } }.filter { signedArea($0) > 1e-4 }
    }

    /// Indices of triangles covering a counter-clockwise simple polygon, by ear clipping.
    static func triangulate(_ points: [Vector2]) -> [[Int]] {
        var next = Array(1 ... points.count), previous = Array(-1 ..< points.count - 1)
        next[points.count - 1] = 0
        previous[0] = points.count - 1
        var remaining = points.count
        func isReflex(_ index: Int) -> Bool {
            cross(points[index] - points[previous[index]], points[next[index]] - points[index]) <= 1e-9
        }
        var reflex = Set(points.indices.filter(isReflex))
        var triangles: [[Int]] = []
        var current = 0
        var misses = 0
        while remaining > 3 {
            let a = previous[current], b = current, c = next[current]
            let isEar = !reflex.contains(b) && !reflex.contains { index in
                index != a && index != c && contains(points[index], triangle: (points[a], points[b], points[c]))
            }
            if isEar || misses > remaining {
                // With no ear left the outline crosses itself; clipping anyway keeps going.
                triangles.append([a, b, c])
                next[a] = c
                previous[c] = a
                reflex.remove(b)
                remaining -= 1
                for index in [a, c] {
                    if isReflex(index) { reflex.insert(index) } else { reflex.remove(index) }
                }
                current = a
                misses = 0
            } else {
                current = c
                misses += 1
            }
        }
        triangles.append([previous[current], current, next[current]])
        return triangles
    }

    private static func contains(_ point: Vector2, triangle: (Vector2, Vector2, Vector2)) -> Bool {
        let (a, b, c) = triangle
        return cross(b - a, point - a) >= 0 && cross(c - b, point - b) >= 0 && cross(a - c, point - c) >= 0
    }
}
