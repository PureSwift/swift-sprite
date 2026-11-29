//
//  Path.swift
//  SpriteCore
//

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif

/// Vector outline built from lines and Bézier curves, in a Y-up coordinate space.
public struct Path: Equatable, Sendable {

    public enum Element: Equatable, Sendable {
        case move(to: Vector2)
        case line(to: Vector2)
        case quadCurve(to: Vector2, control: Vector2)
        case curve(to: Vector2, control1: Vector2, control2: Vector2)
        case close
    }

    /// Straight-segment approximation of one subpath.
    public struct Subpath: Equatable, Sendable {
        public var points: [Vector2]
        public var isClosed: Bool
    }

    public private(set) var elements: [Element] = []

    public init() { }

    public var isEmpty: Bool {
        elements.isEmpty
    }

    public mutating func move(to point: Vector2) {
        elements.append(.move(to: point))
    }

    public mutating func addLine(to point: Vector2) {
        elements.append(.line(to: point))
    }

    public mutating func addQuadCurve(to point: Vector2, control: Vector2) {
        elements.append(.quadCurve(to: point, control: control))
    }

    public mutating func addCurve(to point: Vector2, control1: Vector2, control2: Vector2) {
        elements.append(.curve(to: point, control1: control1, control2: control2))
    }

    public mutating func closeSubpath() {
        elements.append(.close)
    }

    public mutating func addRect(_ rect: Rect) {
        move(to: Vector2(rect.minX, rect.minY))
        addLine(to: Vector2(rect.maxX, rect.minY))
        addLine(to: Vector2(rect.maxX, rect.maxY))
        addLine(to: Vector2(rect.minX, rect.maxY))
        closeSubpath()
    }

    /// Adds a rectangle whose corners are quarter circles of `cornerRadius`, clamped to half the shorter side.
    public mutating func addRoundedRect(_ rect: Rect, cornerRadius: Float) {
        let radius = min(max(cornerRadius, 0), min(rect.width, rect.height) / 2)
        guard radius > 0 else { return addRect(rect) }
        // Control-point offset that makes a cubic approximate a quarter circle.
        let handle = radius * (1 - 0.5522848)
        let (minX, minY, maxX, maxY) = (rect.minX, rect.minY, rect.maxX, rect.maxY)
        move(to: Vector2(minX + radius, minY))
        addLine(to: Vector2(maxX - radius, minY))
        addCurve(to: Vector2(maxX, minY + radius), control1: Vector2(maxX - handle, minY), control2: Vector2(maxX, minY + handle))
        addLine(to: Vector2(maxX, maxY - radius))
        addCurve(to: Vector2(maxX - radius, maxY), control1: Vector2(maxX, maxY - handle), control2: Vector2(maxX - handle, maxY))
        addLine(to: Vector2(minX + radius, maxY))
        addCurve(to: Vector2(minX, maxY - radius), control1: Vector2(minX + handle, maxY), control2: Vector2(minX, maxY - handle))
        addLine(to: Vector2(minX, minY + radius))
        addCurve(to: Vector2(minX + radius, minY), control1: Vector2(minX, minY + handle), control2: Vector2(minX + handle, minY))
        closeSubpath()
    }

    /// Adds the ellipse inscribed in `rect`, starting at its rightmost point and running counter-clockwise.
    public mutating func addEllipse(in rect: Rect) {
        let center = rect.origin + rect.size / 2
        let radius = rect.size / 2
        let k: Float = 0.5522848
        let (cx, cy, rx, ry) = (center.x, center.y, radius.x, radius.y)
        move(to: Vector2(cx + rx, cy))
        addCurve(to: Vector2(cx, cy + ry), control1: Vector2(cx + rx, cy + ry * k), control2: Vector2(cx + rx * k, cy + ry))
        addCurve(to: Vector2(cx - rx, cy), control1: Vector2(cx - rx * k, cy + ry), control2: Vector2(cx - rx, cy + ry * k))
        addCurve(to: Vector2(cx, cy - ry), control1: Vector2(cx - rx, cy - ry * k), control2: Vector2(cx - rx * k, cy - ry))
        addCurve(to: Vector2(cx + rx, cy), control1: Vector2(cx + rx * k, cy - ry), control2: Vector2(cx + rx, cy - ry * k))
        closeSubpath()
    }

    /// Smallest rectangle containing every point of the path, including curve control extents.
    public var boundingBox: Rect {
        let points = flattened().flatMap(\.points)
        guard let first = points.first else { return .zero }
        var low = first, high = first
        for point in points {
            low = pointwiseMin(low, point)
            high = pointwiseMax(high, point)
        }
        return Rect(origin: low, size: high - low)
    }

    /// Approximates the path with straight segments no further than `tolerance` from the curves.
    public func flattened(tolerance: Float = 0.25) -> [Subpath] {
        var subpaths: [Subpath] = []
        var points: [Vector2] = []
        var start = Vector2.zero
        var current = Vector2.zero

        func finish(closed: Bool) {
            if points.count > 1 { subpaths.append(Subpath(points: points, isClosed: closed)) }
            points = []
        }
        func begin(at point: Vector2) {
            if points.isEmpty { points = [point]; start = point }
        }

        for element in elements {
            switch element {
            case .move(let point):
                finish(closed: false)
                points = [point]
                start = point
                current = point
            case .line(let point):
                begin(at: current)
                points.append(point)
                current = point
            case .quadCurve(let point, let control):
                begin(at: current)
                let steps = Self.steps(for: [current, control, point], tolerance: tolerance)
                for step in 1 ... steps {
                    let t = Float(step) / Float(steps), u = 1 - t
                    points.append(current * (u * u) + control * (2 * u * t) + point * (t * t))
                }
                current = point
            case .curve(let point, let control1, let control2):
                begin(at: current)
                let steps = Self.steps(for: [current, control1, control2, point], tolerance: tolerance)
                for step in 1 ... steps {
                    let t = Float(step) / Float(steps), u = 1 - t
                    points.append(current * (u * u * u) + control1 * (3 * u * u * t) + control2 * (3 * u * t * t) + point * (t * t * t))
                }
                current = point
            case .close:
                finish(closed: true)
                current = start
            }
        }
        finish(closed: false)
        return subpaths
    }

    private static func steps(for controls: [Vector2], tolerance: Float) -> Int {
        var length: Float = 0
        for index in 1 ..< controls.count {
            let delta = controls[index] - controls[index - 1]
            length += (delta * delta).sum().squareRoot()
        }
        return min(max(Int((length / max(tolerance, 0.01)).squareRoot().rounded(.up)) * 2, 4), 64)
    }

    // MARK: - Tessellation

    /// Triangles covering the interior of every subpath.
    ///
    /// Subpaths are filled independently: concave outlines work, but holes do not,
    /// and overlapping subpaths are covered by both.
    public func fillTriangles(tolerance: Float = 0.25) -> [[Vector2]] {
        flattened(tolerance: tolerance).flatMap { subpath in
            Self.triangulate(subpath.points)
        }
    }

    /// Convex polygons covering the outline of every subpath at `lineWidth`.
    ///
    /// Open subpaths have butt caps; corners are bevelled. Pieces overlap on the
    /// inside of corners, which matters only for translucent strokes.
    public func strokePolygons(lineWidth: Float, tolerance: Float = 0.25) -> [[Vector2]] {
        let half = lineWidth / 2
        guard half > 0 else { return [] }
        var polygons: [[Vector2]] = []
        for subpath in flattened(tolerance: tolerance) {
            var points: [Vector2] = []
            for point in subpath.points where points.last.map({ $0 != point }) ?? true { points.append(point) }
            if subpath.isClosed, points.count > 1, points.first == points.last { points.removeLast() }
            guard points.count > 1 else { continue }

            let count = points.count
            let segmentCount = subpath.isClosed && count > 2 ? count : count - 1
            func direction(_ segment: Int) -> Vector2 {
                let delta = points[(segment + 1) % count] - points[segment]
                return delta / (delta * delta).sum().squareRoot()
            }
            func leftNormal(_ direction: Vector2) -> Vector2 {
                Vector2(-direction.y, direction.x) * half
            }

            for segment in 0 ..< segmentCount {
                let a = points[segment], b = points[(segment + 1) % count]
                let n = leftNormal(direction(segment))
                polygons.append([a + n, b + n, b - n, a - n])
            }
            // Bevel fills the wedge left open on the outside of each corner.
            let joins = subpath.isClosed && count > 2 ? 0 ..< count : 1 ..< max(count - 1, 1)
            for vertex in joins {
                let before = direction((vertex + segmentCount - 1) % segmentCount)
                let after = direction(vertex % segmentCount)
                let turn = before.x * after.y - before.y * after.x
                guard abs(turn) > 1e-6 else { continue }
                let side: Float = turn > 0 ? -1 : 1
                let p = points[vertex]
                polygons.append([p, p + leftNormal(before) * side, p + leftNormal(after) * side])
            }
        }
        return polygons
    }

    /// Ear-clipping triangulation of one simple polygon; falls back to a fan if the outline degenerates.
    static func triangulate(_ outline: [Vector2]) -> [[Vector2]] {
        var points: [Vector2] = []
        for point in outline where points.last.map({ $0 != point }) ?? true { points.append(point) }
        if points.count > 1, points.first == points.last { points.removeLast() }
        guard points.count >= 3 else { return [] }
        if ClipRegion.signedArea(points) < 0 { points.reverse() }

        func cross(_ o: Vector2, _ a: Vector2, _ b: Vector2) -> Float {
            (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
        }
        var triangles: [[Vector2]] = []
        while points.count > 3 {
            var clipped = false
            for index in points.indices {
                let previous = points[(index + points.count - 1) % points.count]
                let current = points[index]
                let next = points[(index + 1) % points.count]
                guard cross(previous, current, next) > 0 else { continue }
                let containsPoint = points.contains { other in
                    other != previous && other != current && other != next
                        && cross(previous, current, other) >= 0
                        && cross(current, next, other) >= 0
                        && cross(next, previous, other) >= 0
                }
                guard !containsPoint else { continue }
                triangles.append([previous, current, next])
                points.remove(at: index)
                clipped = true
                break
            }
            if !clipped { break }
        }
        for corner in 1 ..< points.count - 1 { triangles.append([points[0], points[corner], points[corner + 1]]) }
        return triangles
    }
}
