//
//  Oracle+Hull.swift
//  Physics2DTests
//

import CBox2D
import Physics2D

extension C {

    // MARK: Hull

    static func b2ComputeHull(_ points: [Physics2D.b2Vec2]) -> Physics2D.b2Hull {
        let cPoints: [CBox2D.b2Vec2] = points.map { reinterpret($0) }
        return reinterpret(CBox2D.b2ComputeHull(cPoints, Int32(cPoints.count)))
    }

    static func b2ValidateHull(_ hull: Physics2D.b2Hull) -> Bool {
        withPointer(hull, CBox2D.b2Hull.self) { CBox2D.b2ValidateHull($0) }
    }

    // MARK: Mover

    static func b2SolvePlanes(_ targetDelta: Physics2D.b2Vec2, _ planes: inout [Physics2D.b2CollisionPlane]) -> Physics2D.b2PlaneSolverResult {
        var cPlanes: [CBox2D.b2CollisionPlane] = planes.map { reinterpret($0) }
        let result = CBox2D.b2SolvePlanes(reinterpret(targetDelta), &cPlanes, Int32(cPlanes.count))
        planes = cPlanes.map { reinterpret($0) }
        return reinterpret(result)
    }

    static func b2ClipVector(_ vector: Physics2D.b2Vec2, _ planes: [Physics2D.b2CollisionPlane]) -> Physics2D.b2Vec2 {
        let cPlanes: [CBox2D.b2CollisionPlane] = planes.map { reinterpret($0) }
        return reinterpret(CBox2D.b2ClipVector(reinterpret(vector), cPlanes, Int32(cPlanes.count)))
    }
}
