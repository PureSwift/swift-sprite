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
/// How a stroke ends an open subpath, like `CGLineCap`.
public enum LineCap: Hashable, Sendable {
    case butt
    case round
    /// Reaches half the line's width past the end.
    case square
}

/// How a stroke turns a corner, like `CGLineJoin`.
public enum LineJoin: Hashable, Sendable {
    /// Extends the edges to meet, unless that reaches farther than the miter limit allows.
    case miter
    case round
    case bevel
}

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

    /// Triangles covering the path's interior by the even-odd rule, as SpriteKit fills shapes: a
    /// point is inside when a ray from it crosses the outline an odd number of times. A subpath
    /// inside another makes a hole whichever way it turns, where subpaths overlap is outside,
    /// and so is the middle of a self-intersecting star. Open subpaths are closed. The triangles
    /// don't overlap.
    public func fillTriangles(tolerance: Float = 0.25) -> [[Vector2]] {
        let outlines: [[Vector2]] = flattened(tolerance: tolerance).compactMap { subpath in
            var points: [Vector2] = []
            for point in subpath.points where points.last.map({ $0 != point }) ?? true { points.append(point) }
            if points.count > 1, points.first == points.last { points.removeLast() }
            return points.count >= 3 ? points : nil
        }
        // One outline that doesn't cross itself is its own interior.
        if outlines.count == 1, !Self.crossesItself(outlines[0]) {
            return Self.triangulate(outlines[0])
        }
        return Self.evenOddTriangles(outlines)
    }

    /// Whether two edges of a closed outline that don't share a corner meet.
    static func crossesItself(_ outline: [Vector2]) -> Bool {
        let count = outline.count
        for i in 0 ..< count {
            for j in i + 1 ..< count where j != i + 1 && !(i == 0 && j == count - 1) {
                if segmentsIntersect(outline[i], outline[(i + 1) % count], outline[j], outline[(j + 1) % count]) {
                    return true
                }
            }
        }
        return false
    }

    private static func segmentsIntersect(_ a: Vector2, _ b: Vector2, _ c: Vector2, _ d: Vector2) -> Bool {
        func cross(_ o: Vector2, _ p: Vector2, _ q: Vector2) -> Float {
            (p.x - o.x) * (q.y - o.y) - (p.y - o.y) * (q.x - o.x)
        }
        let d1 = cross(c, d, a), d2 = cross(c, d, b), d3 = cross(a, b, c), d4 = cross(a, b, d)
        if ((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) && ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0)) { return true }
        func onSegment(_ p: Vector2, _ q: Vector2, _ r: Vector2) -> Bool {
            min(p.x, q.x) <= r.x && r.x <= max(p.x, q.x) && min(p.y, q.y) <= r.y && r.y <= max(p.y, q.y)
        }
        return (d1 == 0 && onSegment(c, d, a)) || (d2 == 0 && onSegment(c, d, b))
            || (d3 == 0 && onSegment(a, b, c)) || (d4 == 0 && onSegment(a, b, d))
    }

    /// The even-odd interior of `outlines` as trapezoids, two triangles each. The outlines are cut
    /// into horizontal slabs at every corner and crossing, so no edges cross within a slab; there,
    /// the edges pair off from left to right, each pair bounding a trapezoid of the inside.
    static func evenOddTriangles(_ outlines: [[Vector2]]) -> [[Vector2]] {
        var edges: [(low: Vector2, high: Vector2)] = []
        for outline in outlines {
            for index in outline.indices {
                let a = outline[index], b = outline[(index + 1) % outline.count]
                if a.y < b.y { edges.append((a, b)) } else if b.y < a.y { edges.append((b, a)) }
            }
        }
        guard !edges.isEmpty else { return [] }
        var levels = edges.flatMap { [$0.low.y, $0.high.y] }
        for i in edges.indices {
            for j in i + 1 ..< edges.count {
                if let y = crossingHeight(edges[i], edges[j]) { levels.append(y) }
            }
        }
        levels.sort()
        var cuts: [Float] = []
        for level in levels where cuts.last.map({ level - $0 > 1e-5 }) ?? true { cuts.append(level) }
        func x(_ edge: (low: Vector2, high: Vector2), at y: Float) -> Float {
            let t = (y - edge.low.y) / (edge.high.y - edge.low.y)
            return edge.low.x + (edge.high.x - edge.low.x) * min(max(t, 0), 1)
        }
        var triangles: [[Vector2]] = []
        for index in 0 ..< max(cuts.count - 1, 0) {
            let bottom = cuts[index], top = cuts[index + 1], middle = (bottom + top) / 2
            let crossing = edges.filter { $0.low.y < middle && $0.high.y > middle }
                .map { (bottom: x($0, at: bottom), top: x($0, at: top), middle: x($0, at: middle)) }
                .sorted { $0.middle < $1.middle }
            for pair in stride(from: 0, to: crossing.count - 1, by: 2) {
                let left = crossing[pair], right = crossing[pair + 1]
                let corners = [Vector2(left.bottom, bottom), Vector2(right.bottom, bottom),
                               Vector2(right.top, top), Vector2(left.top, top)]
                if right.bottom - left.bottom > 1e-6 { triangles.append([corners[0], corners[1], corners[2]]) }
                if right.top - left.top > 1e-6 { triangles.append([corners[0], corners[2], corners[3]]) }
            }
        }
        return triangles
    }

    /// The height at which two edges cross strictly between their ends, if they do.
    private static func crossingHeight(_ a: (low: Vector2, high: Vector2), _ b: (low: Vector2, high: Vector2)) -> Float? {
        let low = max(a.low.y, b.low.y), high = min(a.high.y, b.high.y)
        guard high - low > 1e-6 else { return nil }
        func x(_ edge: (low: Vector2, high: Vector2), at y: Float) -> Float {
            edge.low.x + (edge.high.x - edge.low.x) * (y - edge.low.y) / (edge.high.y - edge.low.y)
        }
        let startGap = x(a, at: low) - x(b, at: low), endGap = x(a, at: high) - x(b, at: high)
        guard (startGap < 0 && endGap > 0) || (startGap > 0 && endGap < 0) else { return nil }
        return low + (high - low) * startGap / (startGap - endGap)
    }

    /// Convex polygons covering the outline of every subpath at `lineWidth`, with the given caps
    /// on open subpaths' ends and joins at corners, as SpriteKit strokes paths. A miter is cut off
    /// flat `miterLimit` times the width from the corner, as measured from SpriteKit, where Core
    /// Graphics would bevel it. Pieces overlap on the inside of corners, which matters only for
    /// translucent strokes.
    public func strokePolygons(lineWidth: Float, cap: LineCap = .butt, join: LineJoin = .bevel,
                               miterLimit: Float = 10, tolerance: Float = 0.25) -> [[Vector2]] {
        let half = lineWidth / 2
        guard half > 0 else { return [] }
        var polygons: [[Vector2]] = []
        // Points around an arc of the line's circle at `center`, from one offset to another, turning
        // counterclockwise.
        func arc(_ center: Vector2, from start: Vector2, to end: Vector2) -> [Vector2] {
            var sweep = atan2f(end.y, end.x) - atan2f(start.y, start.x)
            while sweep < 0 { sweep += 2 * .pi }
            // Steps short enough that the arc strays at most 0.05 points from the circle.
            let step = half > 0.05 ? 2 * acosf(1 - 0.05 / half) : .pi / 2
            let steps = max(2, Int((sweep / step - 1e-3).rounded(.up)))
            let first = atan2f(start.y, start.x)
            return (0 ... steps).map { step in
                let angle = first + sweep * Float(step) / Float(steps)
                return center + Vector2(cosf(angle), sinf(angle)) * half
            }
        }
        for subpath in flattened(tolerance: tolerance) {
            var points: [Vector2] = []
            for point in subpath.points where points.last.map({ $0 != point }) ?? true { points.append(point) }
            if subpath.isClosed, points.count > 1, points.first == points.last { points.removeLast() }
            guard points.count > 1 else { continue }
            let closed = subpath.isClosed && points.count > 2
            let count = points.count
            let segmentCount = closed ? count : count - 1
            func direction(_ segment: Int) -> Vector2 {
                let delta = points[(segment + 1) % count] - points[segment]
                return delta / (delta * delta).sum().squareRoot()
            }
            func leftNormal(_ direction: Vector2) -> Vector2 {
                Vector2(-direction.y, direction.x) * half
            }

            for segment in 0 ..< segmentCount {
                var a = points[segment], b = points[(segment + 1) % count]
                let along = direction(segment)
                // Square caps reach half the width past the ends.
                if !closed, cap == .square {
                    if segment == 0 { a -= along * half }
                    if segment == segmentCount - 1 { b += along * half }
                }
                let n = leftNormal(along)
                polygons.append([a + n, b + n, b - n, a - n])
            }
            if !closed, cap == .round {
                let start = points[0], startNormal = leftNormal(direction(0))
                polygons.append(arc(start, from: startNormal, to: -startNormal))
                let end = points[count - 1], endNormal = leftNormal(direction(segmentCount - 1))
                polygons.append(arc(end, from: -endNormal, to: endNormal))
            }
            // Joins fill the wedge left open on the outside of each corner.
            let joins = closed ? 0 ..< count : 1 ..< max(count - 1, 1)
            for vertex in joins {
                let before = direction((vertex + segmentCount - 1) % segmentCount)
                let after = direction(vertex % segmentCount)
                let turn = before.x * after.y - before.y * after.x
                guard abs(turn) > 1e-6 else { continue }
                // The outside is on the right of a left turn.
                let side: Float = turn > 0 ? -1 : 1
                let p = points[vertex]
                let from = leftNormal(before) * side, to = leftNormal(after) * side
                if join == .round {
                    // Normals turn clockwise through a right turn, so the outside arc runs back.
                    polygons.append([p] + (side > 0 ? arc(p, from: to, to: from) : arc(p, from: from, to: to)))
                } else {
                    polygons.append([p] + Self.joinOutline(at: p, from: from / half, to: to / half, before: before,
                        after: after, radius: half, halfWidth: half,
                        limit: join == .miter ? miterLimit * lineWidth : nil))
                }
            }
        }
        return polygons
    }

    /// Triangles covering the outline of every subpath, three corners each, with each corner's
    /// coverage: whole out to `inner` from the path, fading to nothing at `outer`. With `outer`
    /// equal to `inner`, nothing fades. Butt and square ends are cut off sharply; round caps and
    /// the outsides of joins fade as the sides do. Pieces overlap on the inside of corners, as in
    /// ``strokePolygons(lineWidth:cap:join:miterLimit:tolerance:)``.
    ///
    /// Each corner also has stroke coordinates, as SpriteKit lays a stroke texture along a path,
    /// measured from it: x is the distance along the path from its start, and y runs across the
    /// whole part of the stroke from 0 on its right to 1 on its left. Caps carry on the ends'
    /// coordinates, and joins take the corner's distance, with y one half at the corner and 0 or 1
    /// at the outside. The fading parts carry on the coordinates of what they fade from, with y
    /// held at 0 or 1, as SpriteKit gives a stroke shader.
    public func fadingStrokeTriangles(lineWidth: Float, inner: Float, outer: Float, cap: LineCap = .butt,
                                      join: LineJoin = .bevel, miterLimit: Float = 10, tolerance: Float = 0.25)
        -> (positions: [Vector2], coverage: [Float], strokeCoordinates: [Vector2]) {
        var positions: [Vector2] = []
        var coverage: [Float] = []
        var coordinates: [Vector2] = []
        guard lineWidth > 0, outer >= inner, inner >= 0 else { return (positions, coverage, coordinates) }
        let half = lineWidth / 2
        func triangle(_ a: Vector2, _ b: Vector2, _ c: Vector2, _ ca: Float, _ cb: Float, _ cc: Float,
                      _ coordinate: (Vector2) -> Vector2) {
            positions += [a, b, c]
            coverage += [ca, cb, cc]
            coordinates += [coordinate(a), coordinate(b), coordinate(c)]
        }
        /// A strip from an outline at `inner`, whole, to the same outline at `outer`, clear.
        func fade(_ innerPoints: [Vector2], _ outerPoints: [Vector2], _ coordinate: (Vector2) -> Vector2) {
            guard outer > inner else { return }
            let held: (Vector2) -> Vector2 = { point in
                let value = coordinate(point)
                return Vector2(value.x, min(max(value.y, 0), 1))
            }
            for index in 0 ..< innerPoints.count - 1 {
                let a = innerPoints[index], b = innerPoints[index + 1]
                let c = outerPoints[index + 1], d = outerPoints[index]
                triangle(a, b, c, 1, 1, 0, held)
                triangle(a, c, d, 1, 0, 0, held)
            }
        }
        /// The whole part of a wedge or cap: a fan from `center` out to an outline at `inner`.
        func fan(_ center: Vector2, _ points: [Vector2], _ coordinate: (Vector2) -> Vector2) {
            guard inner > 0 else { return }
            for index in 0 ..< points.count - 1 {
                triangle(center, points[index], points[index + 1], 1, 1, 1, coordinate)
            }
        }
        /// Unit directions around an arc, turning counterclockwise from one to the other.
        func arc(from start: Vector2, to end: Vector2) -> [Vector2] {
            var sweep = atan2f(end.y, end.x) - atan2f(start.y, start.x)
            while sweep < 0 { sweep += 2 * .pi }
            let step = outer > 0.05 ? 2 * acosf(1 - 0.05 / outer) : .pi / 2
            let steps = max(2, Int((sweep / step - 1e-3).rounded(.up)))
            let first = atan2f(start.y, start.x)
            return (0 ... steps).map { step in
                let angle = first + sweep * Float(step) / Float(steps)
                return Vector2(cosf(angle), sinf(angle))
            }
        }
        /// Stroke coordinates laid along a segment from `origin`, `distance` along the path.
        func along(_ origin: Vector2, _ direction: Vector2, _ distance: Float) -> (Vector2) -> Vector2 {
            let normal = Vector2(-direction.y, direction.x)
            return { point in
                let offset = point - origin
                return Vector2(distance + (offset * direction).sum(),
                               inner > 0 ? ((offset * normal).sum() + inner) / (2 * inner) : 0.5)
            }
        }
        for subpath in flattened(tolerance: tolerance) {
            var points: [Vector2] = []
            for point in subpath.points where points.last.map({ $0 != point }) ?? true { points.append(point) }
            if subpath.isClosed, points.count > 1, points.first == points.last { points.removeLast() }
            guard points.count > 1 else { continue }
            let closed = subpath.isClosed && points.count > 2
            let count = points.count
            let segmentCount = closed ? count : count - 1
            func direction(_ segment: Int) -> Vector2 {
                let delta = points[(segment + 1) % count] - points[segment]
                return delta / (delta * delta).sum().squareRoot()
            }
            func leftNormal(_ direction: Vector2) -> Vector2 {
                Vector2(-direction.y, direction.x)
            }
            // How far along the path each point is.
            var distances: [Float] = [0]
            for segment in 0 ..< segmentCount {
                let delta = points[(segment + 1) % count] - points[segment]
                distances.append(distances[segment] + (delta * delta).sum().squareRoot())
            }

            for segment in 0 ..< segmentCount {
                var a = points[segment], b = points[(segment + 1) % count]
                let direction = direction(segment)
                let coordinate = along(points[segment], direction, distances[segment])
                if !closed, cap == .square {
                    if segment == 0 { a -= direction * half }
                    if segment == segmentCount - 1 { b += direction * half }
                }
                let n = leftNormal(direction)
                if inner > 0 {
                    triangle(a + n * inner, b + n * inner, b - n * inner, 1, 1, 1, coordinate)
                    triangle(a + n * inner, b - n * inner, a - n * inner, 1, 1, 1, coordinate)
                }
                for side in [n, -n] {
                    fade([a + side * inner, b + side * inner], [a + side * outer, b + side * outer], coordinate)
                }
            }
            if !closed, cap == .round {
                let ends = [(points[0], leftNormal(direction(0)), along(points[0], direction(0), 0)),
                            (points[count - 1], -leftNormal(direction(segmentCount - 1)),
                             along(points[count - 1], direction(segmentCount - 1), distances[segmentCount]))]
                for (center, normal, coordinate) in ends {
                    let directions = arc(from: normal, to: -normal)
                    let innerPoints = directions.map { center + $0 * inner }
                    fan(center, innerPoints, coordinate)
                    fade(innerPoints, directions.map { center + $0 * outer }, coordinate)
                }
            }
            let joins = closed ? 0 ..< count : 1 ..< max(count - 1, 1)
            for vertex in joins {
                let before = direction((vertex + segmentCount - 1) % segmentCount)
                let after = direction(vertex % segmentCount)
                let turn = before.x * after.y - before.y * after.x
                guard abs(turn) > 1e-6 else { continue }
                let side: Float = turn > 0 ? -1 : 1
                let p = points[vertex]
                let from = leftNormal(before) * side, to = leftNormal(after) * side
                let innerPoints: [Vector2], outerPoints: [Vector2]
                if join == .round {
                    let directions = side > 0 ? arc(from: to, to: from) : arc(from: from, to: to)
                    innerPoints = directions.map { p + $0 * inner }
                    outerPoints = directions.map { p + $0 * outer }
                } else {
                    let limit = join == .miter ? miterLimit * lineWidth : nil
                    innerPoints = Self.joinOutline(at: p, from: from, to: to, before: before, after: after,
                        radius: inner, halfWidth: half, limit: limit)
                    outerPoints = Self.joinOutline(at: p, from: from, to: to, before: before, after: after,
                        radius: outer, halfWidth: half, limit: limit)
                }
                // A closing corner takes the whole length of the path.
                let distance = vertex == 0 ? distances[segmentCount] : distances[vertex]
                let outside: Float = side > 0 ? 1 : 0
                fan(p, innerPoints) { Vector2(distance, $0 == p ? 0.5 : outside) }
                fade(innerPoints, outerPoints) { _ in Vector2(distance, outside) }
            }
        }
        return (positions, coverage, coordinates)
    }

    /// The length of every subpath's outline, closed subpaths' closing segments included, as a
    /// stroke shader reads it in `u_path_length`.
    public func length(tolerance: Float = 0.25) -> Float {
        flattened(tolerance: tolerance).reduce(0) { total, subpath in
            var points: [Vector2] = []
            for point in subpath.points where points.last.map({ $0 != point }) ?? true { points.append(point) }
            if subpath.isClosed, points.count > 2, points.first != points.last { points.append(points[0]) }
            return total + zip(points, points.dropFirst()).reduce(0) { sum, pair in
                let delta = pair.1 - pair.0
                return sum + (delta * delta).sum().squareRoot()
            }
        }
    }

    /// The outside edge of a bevel or miter join at `corner`, from the side `radius` out along the
    /// unit normal `from` to the side `radius` out along `to`, for a stroke `halfWidth` either side of
    /// its path. A miter, measured from SpriteKit, reaches `limit` from the corner along the
    /// bisector and is cut off flat there, unless the whole miter fits; it never stops short of
    /// the bevel. Without a limit, the join is a bevel. Outlines at other radii are those at the
    /// half width moved out or in, so a stroke fades evenly around the join. Bevels and cut miters
    /// have four points, the middle two on the cut; whole miters have three.
    static func joinOutline(at corner: Vector2, from: Vector2, to: Vector2, before: Vector2, after: Vector2,
                            radius: Float, halfWidth: Float, limit: Float?) -> [Vector2] {
        let a = corner + from * radius, b = corner + to * radius
        let sum = from + to
        let length = (sum * sum).sum().squareRoot()
        guard length > 1e-6 else { return [a, b] }
        let bisector = sum / length
        // The sine of half the angle between the segments, and the cosine between a normal and the bisector.
        let halfAngleSine = (from * bisector).sum()
        let bevel = halfWidth * halfAngleSine
        var cut = max(limit ?? bevel, bevel)
        if limit != nil, halfAngleSine > 0, cut >= halfWidth / halfAngleSine {
            return [a, corner + bisector * (radius / halfAngleSine), b]
        }
        cut += radius - halfWidth
        // Along each side, past its end, to the cut.
        let alongA = (before * bisector).sum(), alongB = -(after * bisector).sum()
        let reachA = alongA > 1e-6 ? max(0, (cut - radius * halfAngleSine) / alongA) : 0
        let reachB = alongB > 1e-6 ? max(0, (cut - radius * halfAngleSine) / alongB) : 0
        return [a, a + before * reachA, b - after * reachB, b]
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
